"""Behavioral invariants for the portable motion and scoring model."""

import math
import unittest

import numpy as np

from cops_mouse.model import (
    RewardAccumulator,
    TaskConfig,
    generate_trajectory,
    sample_peak,
    sample_reward,
)


class ConfigTests(unittest.TestCase):
    def test_nominal_geometry_and_ceil_duration(self):
        self.assertEqual(TaskConfig().nsteps, 540)
        self.assertEqual(TaskConfig(duration_s=0.11, step_hz=30).nsteps, 4)
        self.assertAlmostEqual(TaskConfig().radius_fraction, 2 / 26)

    def test_invalid_settings_fail_before_display(self):
        for setting in (
            {"trials": 0}, {"trials": 1.5}, {"targets": 3}, {"targets": True},
            {"display_hz": 0}, {"duration_s": float("nan")}, {"step_hz": 0},
            {"field_deg": float("inf")}, {"radius_deg": 13}, {"reward_sigma_deg": 0},
            {"peak_multiplier": 0.5}, {"threshold": -1}, {"reward_reference_hz": 0},
            {"step_sigma": -1}, {"step_cap": 0}, {"hidden_fraction": 0.51},
            {"visibility": 1.01}, {"seed": -1},
            {"reward_refractory_s": -0.1}, {"initial_radius": 1.01},
            {"boundary_max_attempts": 0}, {"boundary_max_attempts": 1.5},
            {"max_peak_distance_deg": -1}, {"closeness_radius_multiplier": 0},
        ):
            with self.subTest(setting=setting), self.assertRaises(ValueError):
                TaskConfig(**setting)

    def test_defaults_come_from_central_settings(self):
        from cops_mouse.settings import load_settings

        defaults = load_settings()
        config = TaskConfig()
        self.assertEqual(config.reward_reference_hz, defaults["reward"]["reference_hz"])
        self.assertEqual(config.reward_refractory_s, defaults["reward"]["refractory_s"])
        self.assertEqual(config.initial_radius, defaults["motion"]["initial_radius"])


class MotionTests(unittest.TestCase):
    def test_seed_reproduces_paths_and_opposite_start(self):
        config = TaskConfig()
        first = generate_trajectory(config, np.random.default_rng(12))
        second = generate_trajectory(config, np.random.default_rng(12))
        np.testing.assert_array_equal(first, second)
        np.testing.assert_allclose(first[0, 0] + first[0, 1], [1, 1])
        self.assertEqual(first.shape, (540, 2, 2))
        self.assertAlmostEqual(np.linalg.norm(first[0, 0] - 0.5), 0.5 * (0.5 - 2 / 26))
        other = generate_trajectory(config, np.random.default_rng(13))
        self.assertFalse(np.array_equal(first, other))

    def test_rejection_bounds_hold_even_for_large_steps(self):
        config = TaskConfig(duration_s=4, step_sigma=4)
        paths = generate_trajectory(config, np.random.default_rng(8))
        low = config.radius_fraction * (1 - 2 * config.hidden_fraction)
        self.assertTrue(np.all(paths >= low))
        self.assertTrue(np.all(paths <= 1 - low))

    def test_zero_motion_and_single_step(self):
        config = TaskConfig(targets=1, duration_s=0.01, step_sigma=0)
        self.assertEqual(generate_trajectory(config, np.random.default_rng(1)).shape, (1, 1, 2))
        config = TaskConfig(targets=1, duration_s=1, step_sigma=0)
        paths = generate_trajectory(config, np.random.default_rng(1))
        np.testing.assert_array_equal(paths, np.repeat(paths[:1], config.nsteps, axis=0))

    def test_step_cap_is_in_normalized_walk_units(self):
        config = TaskConfig(duration_s=10, hidden_fraction=0)
        paths = generate_trajectory(config, np.random.default_rng(31))
        largest = np.abs(np.diff(paths, axis=0)).max()
        expected_cap = config.step_sigma * config.step_cap * (0.5 - config.radius_fraction)
        self.assertLessEqual(largest, expected_cap + 1e-14)

    def test_reward_peak_disk_and_seed(self):
        config = TaskConfig()
        rng = np.random.default_rng(3)
        peaks = np.array([sample_peak(config, rng) for _ in range(500)])
        self.assertTrue(np.all(np.linalg.norm(peaks - 0.5, axis=1) <= 10 / 26))
        np.testing.assert_array_equal(
            sample_peak(config, np.random.default_rng(4)),
            sample_peak(config, np.random.default_rng(4)),
        )

    def test_configured_initial_radius_and_peak_distance_are_used(self):
        config = TaskConfig(initial_radius=.8, max_peak_distance_deg=0, step_sigma=0)
        paths = generate_trajectory(config, np.random.default_rng(5))
        self.assertAlmostEqual(np.linalg.norm(paths[0, 0] - .5), .8 * (.5 - config.radius_fraction))
        np.testing.assert_array_equal(sample_peak(config, np.random.default_rng(6)), [.5, .5])


class RewardTests(unittest.TestCase):
    def setUp(self):
        self.config = TaskConfig()
        self.cursor = np.array([0.5, 0.5])

    def test_reward_formula_at_peak_and_halfway_to_cutoff(self):
        radius = 2.5 * self.config.radius_fraction
        targets = np.array([[0.5 + radius / 2, 0.5]])
        close, multiplier, rate = sample_reward(self.cursor, targets, self.config, self.cursor)
        self.assertAlmostEqual(close, 0.5)
        self.assertEqual(multiplier, 2.25)
        self.assertAlmostEqual(rate, 1.125)

    def test_nearest_target_and_landscape_at_cursor(self):
        peak = np.array([0.5 + 3.5 / 26, 0.5])
        targets = np.array([[0.1, 0.1], [0.5, 0.5]])
        close, multiplier, rate = sample_reward(self.cursor, targets, self.config, peak)
        self.assertEqual(close, 1)
        self.assertAlmostEqual(multiplier, 1 + 1.25 * math.exp(-0.5))
        self.assertEqual(rate, multiplier)

    def test_no_closeness_beyond_reward_radius(self):
        close, multiplier, rate = sample_reward(
            self.cursor, np.array([[0, 0]]), self.config, self.cursor
        )
        self.assertEqual(close, 0)
        self.assertEqual(multiplier, 2.25)
        self.assertEqual(rate, 0)

    def test_configured_closeness_radius_is_used(self):
        config = TaskConfig(closeness_radius_multiplier=1)
        targets = np.array([[.5 + config.radius_fraction / 2, .5]])
        close, _, _ = sample_reward(self.cursor, targets, config, self.cursor)
        self.assertAlmostEqual(close, .5)

    def test_invalid_or_outside_samples_earn_nothing(self):
        for value in (-0.001, 1.001, float("nan"), float("inf")):
            with self.subTest(value=value):
                self.assertEqual(
                    sample_reward(np.array([value, 0.5]), self.cursor[None], self.config, self.cursor),
                    (0, 0, 0),
                )
        self.assertEqual(
            sample_reward(self.cursor, np.array([[float("nan"), 0.5]]), self.config, self.cursor),
            (0, 0, 0),
        )

    def test_threshold_is_strict_and_overshoot_does_not_carry(self):
        accumulator = RewardAccumulator(threshold=150, reference_hz=500, refractory_s=0)
        self.assertFalse(accumulator.update(1, 0.3))
        self.assertEqual(accumulator.pending, 150)
        self.assertTrue(accumulator.update(1, 0.01))
        self.assertEqual(accumulator.points, 1)
        self.assertEqual(accumulator.pending, 0)
        self.assertEqual(accumulator.total_evidence, 155)
        self.assertFalse(accumulator.update(1, 0.29))
        self.assertEqual(accumulator.points, 1)

    def test_at_most_one_crossing_and_invalid_rate_adds_nothing(self):
        accumulator = RewardAccumulator(150, 500, refractory_s=0)
        self.assertTrue(accumulator.update(2, 1))
        self.assertEqual(accumulator.points, 1)
        self.assertEqual(accumulator.pending, 0)
        for rate in (0, -1, float("nan"), float("inf")):
            self.assertFalse(accumulator.update(rate, 0.1))
        self.assertEqual(accumulator.total_evidence, 1000)
        for dt in (-1, float("nan"), float("inf")):
            with self.subTest(dt=dt), self.assertRaises(ValueError):
                accumulator.update(1, dt)

    def test_elapsed_time_evidence_independent_of_display_cadence(self):
        evidence = []
        for hz in (30, 60, 120, 240, 500, 1000):
            accumulator = RewardAccumulator(1e6, 240, refractory_s=0)
            for _ in range(hz):
                accumulator.update(1.25, 1 / hz)
            evidence.append(accumulator.total_evidence)
        np.testing.assert_allclose(evidence, np.full(6, 300), rtol=1e-13)

    def test_monkey_reference_weights_and_irregular_intervals(self):
        self.assertEqual(TaskConfig().reward_reference_hz, 240)
        for interval, weight in ((1 / 240, 1), (.002, .48), (1 / 120, 2)):
            accumulator = RewardAccumulator(1e6, 240, refractory_s=0)
            accumulator.update(1, interval)
            self.assertAlmostEqual(accumulator.total_evidence, weight)
        accumulator = RewardAccumulator(1e6, 240, refractory_s=0)
        for interval in (.002, .014, .1, .004, .38, .5):
            accumulator.update(1.25, interval)
        self.assertAlmostEqual(accumulator.total_evidence, 300)

    def test_refractory_is_strict_and_retains_accumulated_evidence(self):
        accumulator = RewardAccumulator(1, 100, refractory_s=.25)
        # First reward is not delayed by an initial refractory period.
        self.assertTrue(accumulator.update(2, .01, now_s=.1))
        self.assertEqual(accumulator.last_reward_s, .1)
        self.assertAlmostEqual(accumulator.refractory_remaining_s, .25)
        self.assertFalse(accumulator.update(2, .1, now_s=.2))
        self.assertEqual(accumulator.pending, 20)
        self.assertAlmostEqual(accumulator.refractory_remaining_s, .15)
        # Exact gate boundary remains closed; a valid zero-rate sample may release it.
        self.assertFalse(accumulator.update(0, 0, now_s=.35))
        self.assertTrue(accumulator.update(0, 0, now_s=.350001))
        self.assertEqual(accumulator.pending, 0)
        self.assertEqual(accumulator.total_evidence, 22)
        self.assertEqual(accumulator.points, 2)

    def test_invalid_samples_advance_clock_without_releasing_pending_reward(self):
        accumulator = RewardAccumulator(1, 100, refractory_s=.25)
        self.assertTrue(accumulator.update(2, .01, now_s=.1))
        self.assertFalse(accumulator.update(2, .1, now_s=.2))
        self.assertFalse(accumulator.update(2, .1, now_s=1, valid=False))
        self.assertEqual(accumulator.elapsed_s, 1)
        self.assertEqual(accumulator.refractory_remaining_s, 0)
        self.assertEqual(accumulator.pending, 20)
        for rate in (-1, float("nan"), float("inf")):
            self.assertFalse(accumulator.update(rate, .1, now_s=1))
        self.assertEqual(accumulator.pending, 20)
        self.assertTrue(accumulator.update(0, 0, now_s=1))
        self.assertEqual(accumulator.total_evidence, 22)

    def test_refractory_uses_wall_time_not_capped_evidence_interval(self):
        accumulator = RewardAccumulator(1, 100, refractory_s=.25)
        self.assertTrue(accumulator.update(2, .01, now_s=.1))
        # A long unobserved gap opens the gate, but only .01 s contributes evidence.
        self.assertTrue(accumulator.update(2, .01, now_s=10))
        self.assertEqual(accumulator.total_evidence, 4)
        self.assertEqual(accumulator.last_reward_s, 10)
        with self.assertRaises(ValueError):
            accumulator.update(1, .01, now_s=9)
        self.assertEqual(accumulator.elapsed_s, 10)

    def test_high_reference_rate_cannot_bypass_refractory(self):
        limited = RewardAccumulator(150, 500, refractory_s=.25)
        unlimited = RewardAccumulator(150, 500, refractory_s=0)
        event_times = []
        for index in range(1, 1001):
            now = index / 1000
            if limited.update(2.25, .001, now_s=now):
                event_times.append(now)
            unlimited.update(2.25, .001, now_s=now)
        self.assertLess(limited.points, unlimited.points)
        self.assertGreaterEqual(len(event_times), 2)
        self.assertTrue(all(right - left > .25 for left, right in zip(event_times, event_times[1:])))
        self.assertAlmostEqual(limited.total_evidence, unlimited.total_evidence)


if __name__ == "__main__":
    unittest.main()
