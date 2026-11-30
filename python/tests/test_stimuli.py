"""Equation and real-bank checks for the Python stimulus implementation."""

import json
from pathlib import Path

import numpy as np
import pytest
from scipy.io import loadmat, savemat

from cops_mouse.stimuli import StimulusComposer, TextureBank, discover_banks


REPO_ROOT = Path(__file__).resolve().parents[2]
BUNDLED_ROOT = REPO_ROOT / "test_data" / "test_stim"


def make_bank(root):
    image = root / "image"
    for directory, prefix in (("full", "full_tp"), ("scramble", "scramble_tp")):
        folder = image / "noise1" / directory
        folder.mkdir(parents=True)
        for i in range(2):
            values = np.arange(16, dtype=float).reshape(4, 4) * (i + 1) + (80 if directory == "full" else 20)
            savemat(folder / f"{directory}_{i + 1:04}.mat", {prefix: values})
    return image


def test_existing_bank_loads_exact_source_and_cycles():
    if not BUNDLED_ROOT.is_dir():
        pytest.skip("Bundled stimulus data is absent")
    image = discover_banks(BUNDLED_ROOT)[0]
    bank = TextureBank(image)
    target, background = bank.frames(0)
    stored_target = loadmat(bank.target_files[0])["full_tp"]
    stored_background = loadmat(bank.background_files[0])["scramble_tp"]
    np.testing.assert_array_equal(target, stored_target)
    np.testing.assert_allclose(background, stored_background + stored_target.mean() - stored_background.mean(), atol=1e-12)
    np.testing.assert_array_equal(bank.frames(len(bank.target_files))[0], target)
    assert not target.flags.writeable
    assert bank.size == 320
    json.dumps(bank.metadata)


def test_discovery_static_gray_and_rotation(tmp_path):
    image = make_bank(tmp_path)
    assert discover_banks(tmp_path) == [image]
    assert discover_banks(image) == [image]
    assert discover_banks(image / "noise1") == [image]
    dynamic = TextureBank(image)
    static = TextureBank(image, background="static")
    gray = TextureBank(image, background="gray")
    np.testing.assert_allclose(static.frames(1)[1] - static.frames(1)[1].mean(), static.frames(0)[1] - static.frames(0)[1].mean())
    assert not np.allclose(dynamic.frames(1)[1], static.frames(1)[1])
    target, background = gray.frames(1)
    np.testing.assert_array_equal(background, np.full((4, 4), target.mean()))
    rotated = TextureBank(image, rotation_k=1)
    np.testing.assert_array_equal(rotated.frames(0)[0], np.rot90(dynamic.frames(0)[0]))
    assert TextureBank(image, background="gray", noise_level=5).noise_dir == image / "noise1"
    with pytest.raises(ValueError, match="noise directory"):
        TextureBank(image, noise_level=5)


def test_coherence_selects_stored_mix_and_does_not_change_it(tmp_path):
    image = make_bank(tmp_path)
    folder = image / "noise1" / "mix50"
    folder.mkdir()
    values = np.arange(16).reshape(4, 4) + 100
    savemat(folder / "mix50_0001.mat", {"mix_tpi": values})
    bank = TextureBank(image, coherence=0.5)
    np.testing.assert_array_equal(bank.frames(0)[0], values)
    with pytest.raises(ValueError, match="Incomplete texture"):
        TextureBank(image, coherence=0.25)


def test_overlapping_masks_match_independent_formula_and_rounding():
    target = np.full((5, 5), 80.0)
    background = np.full((5, 5), 20.0)
    composer = StimulusComposer(5, radius_px=3, visibility=0.5, normalize=False, local_mean=False)
    actual = composer.compose(target, background, [[2, 2], [2, 2]])
    y, x = np.mgrid[:5, :5]
    mask = 0.5 * np.exp(-((x - 2) ** 2 + (y - 2) ** 2) / 2)
    expected = np.floor(np.clip(20 * (1 - mask) ** 2 + 2 * 80 * mask, 1, 254) + 0.5).astype(np.uint8)
    np.testing.assert_array_equal(actual, expected)
    assert actual[2, 2] == 85


def test_local_mean_changes_only_circle_before_gaussian_blending():
    target = np.arange(49, dtype=float).reshape(7, 7) + 60
    background = np.full((7, 7), 30.0)
    composer = StimulusComposer(7, radius_px=1, normalize=False, local_mean=True)
    actual = composer.compose(target, background, [[3, 3]])
    y, x = np.mgrid[:7, :7]
    distances = (x - 3) ** 2 + (y - 3) ** 2
    circle = distances <= 1
    adjusted = target.copy()
    adjusted[circle] += 30 - target[circle].mean()
    mask = np.exp(-distances / (2 / 9))
    expected = np.floor(np.clip(background * (1 - mask) + adjusted * mask, 1, 254) + 0.5).astype(np.uint8)
    np.testing.assert_array_equal(actual, expected)
    assert actual[3, 3] == 30
    assert target[3, 3] == 84


def test_composite_statistics_reference_is_first_frame():
    first = np.arange(25, dtype=float).reshape(5, 5) + 60
    composer = StimulusComposer(5, radius_px=1, visibility=0, local_mean=False, normalize=True)
    baseline = composer.compose(first, first, [[2, 2]])
    normalized = composer.compose(first, first * 2 + 12, [[2, 2]])
    np.testing.assert_array_equal(normalized, baseline)
    unnormalized = StimulusComposer(5, radius_px=1, visibility=0, normalize=False).compose(first, first * 2 + 12, [[2, 2]])
    assert not np.array_equal(unnormalized, baseline)


def test_clipping_and_invalid_data(tmp_path):
    composer = StimulusComposer(4, radius_px=1, visibility=0, normalize=False)
    result = composer.compose(np.ones((4, 4)), np.full((4, 4), 0.5), [[0, 0]])
    assert np.all(result == 1)
    with pytest.raises(ValueError, match="non-finite"):
        composer.compose(np.full((4, 4), np.nan), np.ones((4, 4)), [[0, 0]])
    with pytest.raises(ValueError, match="one or two finite"):
        composer.compose(np.ones((4, 4)), np.ones((4, 4)), [[np.nan, 0]])
    with pytest.raises(ValueError, match="square"):
        composer.compose(np.ones((4, 3)), np.ones((4, 4)), [[0, 0]])
    image = make_bank(tmp_path)
    bad = image / "noise1" / "full" / "full_0003.mat"
    savemat(bad, {"full_tp": np.full((4, 4), np.nan)})
    bank = TextureBank(image)
    with pytest.raises(ValueError, match="non-finite"):
        bank.frames(2)
    with pytest.raises(ValueError, match="nonnegative"):
        bank.frames(-1)
