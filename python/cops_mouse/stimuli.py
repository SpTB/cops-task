"""Load existing CoPs texture banks and compose mouse-task stimulus images.

Coordinates supplied to :class:`StimulusComposer` are zero-based image pixels,
with x to the right and y down. All loading and composition runs in Python;
MAT files are data and do not require a MATLAB installation.
"""

from __future__ import annotations

from functools import lru_cache
from pathlib import Path

import numpy as np
from numpy.typing import ArrayLike, NDArray
from scipy.io import loadmat


def _is_image_dir(path: Path) -> bool:
    return path.is_dir() and any(
        child.is_dir() and child.name.startswith("noise")
        and (child / "full").is_dir() and (child / "scramble").is_dir()
        for child in path.iterdir()
    )


def discover_banks(root: Path) -> list[Path]:
    """Return sorted image directories from a session root or one image directory.

    A ``noiseN`` directory is also accepted for convenience. Discovery deliberately
    does not recurse through arbitrary directory trees.
    """
    root = Path(root).expanduser().resolve()
    if not root.is_dir():
        raise ValueError(f"Stimulus directory does not exist: {root}")
    if root.name.startswith("noise") and (root / "full").is_dir():
        root = root.parent
    if _is_image_dir(root):
        return [root]
    banks = sorted(path for path in root.iterdir() if _is_image_dir(path))
    if not banks:
        raise ValueError(
            f"No CoPs texture banks found in {root}; expected "
            "<image>/noise1/full/*.mat and <image>/noise1/scramble/*.mat"
        )
    return banks


def _validated_image(value: ArrayLike, label: str, size: int | None = None) -> NDArray:
    raw = np.asarray(value)
    if (raw.ndim != 2 or raw.shape[0] != raw.shape[1] or raw.shape[0] < 2
            or not np.issubdtype(raw.dtype, np.number) or np.iscomplexobj(raw)):
        raise ValueError(f"{label} must contain a real square grayscale image")
    image = np.asarray(raw, dtype=np.float64)
    if not np.isfinite(image).all():
        raise ValueError(f"{label} contains non-finite pixel values")
    if size is not None and image.shape != (size, size):
        raise ValueError(f"{label} has shape {image.shape}; expected {(size, size)}")
    return image


@lru_cache(maxsize=64)
def _load_image(path: str, fields: tuple[str, ...]) -> NDArray:
    """Cache at most 64 source arrays; never expose a mutable cached image."""
    try:
        data = loadmat(path)
    except (NotImplementedError, ValueError, OSError) as exc:
        raise ValueError(
            f"Cannot read texture {path}: {exc}. Use conventional MAT v5/v7 "
            "files; MATLAB v7.3/HDF5 texture files are not supported."
        ) from exc
    for field in fields:
        if field in data:
            image = _validated_image(data[field], f"{path} variable {field}")
            image.setflags(write=False)
            return image
    raise ValueError(f"Texture {path} has none of the expected variables: {', '.join(fields)}")


class TextureBank:
    """A single stored image's full/scrambled sequence, cycling frame indices.

    ``background`` chooses dynamic, static (first scramble frame), or gray.
    ``coherence`` below 1 selects an existing ``mixXX`` sequence; it does not
    synthesize an approximate replacement for a missing coherence level.
    Returned images have floating-point luminance on the source 0–255 scale.
    """

    def __init__(
        self,
        image_dir: Path,
        background: str = "dynamic",
        noise_level: int = 1,
        coherence: float = 1.0,
        rotation_k: int = 0,
    ) -> None:
        if background not in {"dynamic", "static", "gray"}:
            raise ValueError("background must be dynamic, static, or gray")
        if isinstance(noise_level, bool) or int(noise_level) != noise_level or noise_level < 1:
            raise ValueError("noise_level must be a positive integer")
        if not np.isfinite(coherence) or not 0 <= coherence <= 1:
            raise ValueError("coherence must be between 0 and 1")
        if isinstance(rotation_k, bool) or int(rotation_k) != rotation_k:
            raise ValueError("rotation_k must be an integer number of quarter turns")
        path = Path(image_dir).expanduser().resolve()
        explicit_noise = path if path.name.startswith("noise") and (path / "full").is_dir() else None
        self.image_dir = path.parent if explicit_noise is not None else path
        available = sorted(
            child for child in self.image_dir.glob("noise*")
            if child.is_dir() and (child / "full").is_dir() and (child / "scramble").is_dir()
        )
        requested = self.image_dir / f"noise{int(noise_level)}"
        if background == "dynamic":
            self.noise_dir = explicit_noise or requested
        else:
            self.noise_dir = explicit_noise or (requested if requested in available else next(iter(available), requested))
        if not self.noise_dir.is_dir():
            raise ValueError(f"Requested noise directory does not exist: {self.noise_dir}")
        self.background = background
        self.rotation_k = int(rotation_k) % 4
        if abs(coherence - 1) < 1e-9:
            target_name = "full"
            self._target_fields = ("full_tp",)
        else:
            percent = int(np.floor(coherence * 100 + 0.5))
            candidates = [f"mix{percent:02d}", f"mix{percent}"]
            target_name = next((name for name in candidates if (self.noise_dir / name).is_dir()), candidates[0])
            self._target_fields = ("mix_tpi", f"{target_name}_tp", f"{target_name}_tpi", "full_tp")
        self.target_files = tuple(sorted((self.noise_dir / target_name).glob(f"{target_name}*.mat")))
        self.background_files = tuple(sorted((self.noise_dir / "scramble").glob("scramble*.mat")))
        if not self.target_files or not self.background_files:
            raise ValueError(
                f"Incomplete texture bank {self.noise_dir}: found {len(self.target_files)} "
                f"{target_name} frames and {len(self.background_files)} scramble frames"
            )
        first = _load_image(str(self.target_files[0]), self._target_fields)
        self.size = first.shape[0]
        self.metadata = {
            "image_dir": str(self.image_dir),
            "noise_dir": str(self.noise_dir),
            "background": background,
            "coherence": float(coherence),
            "rotation_k": self.rotation_k,
            "size": self.size,
            "target_files": [str(file) for file in self.target_files],
            "background_files": [str(file) for file in self.background_files],
        }

    def frames(self, step: int) -> tuple[NDArray, NDArray]:
        """Return the target/background pair for zero-based ``step``.

        Mean adjustment is performed on a new array; loaded source arrays are
        unchanged. Rotation applies to target and background together.
        """
        if isinstance(step, bool) or int(step) != step or step < 0:
            raise ValueError("step must be a nonnegative integer")
        step = int(step)
        target = _load_image(str(self.target_files[step % len(self.target_files)]), self._target_fields)
        _validated_image(target, "target", self.size)
        if self.background == "gray":
            background = np.full(target.shape, target.mean(), dtype=np.float64)
        else:
            index = step % len(self.background_files) if self.background == "dynamic" else 0
            source = _load_image(str(self.background_files[index]), ("scramble_tp",))
            _validated_image(source, "background", self.size)
            background = source + (target.mean() - source.mean())
        if self.rotation_k:
            target = np.rot90(target, self.rotation_k)
            background = np.rot90(background, self.rotation_k)
        return target, background


class StimulusComposer:
    """Compose the original Gaussian masks and optional per-trial normalization.

    Create a fresh composer for each trial: its first composed frame establishes
    the reference mean and sample standard deviation for ``compositeStats``.
    Set ``normalize=False`` for static and gray backgrounds.
    """

    def __init__(
        self,
        size: int,
        radius_px: float,
        visibility: float = 1.0,
        mask_sigma_mult: float = 1.0,
        normalize: bool = True,
        local_mean: bool = True,
    ) -> None:
        if isinstance(size, bool) or int(size) != size or size < 2:
            raise ValueError("size must be an integer of at least 2 pixels")
        if not np.isfinite(radius_px) or radius_px <= 0:
            raise ValueError("radius_px must be finite and positive")
        if not np.isfinite(visibility) or not 0 <= visibility <= 1:
            raise ValueError("visibility must be between 0 and 1")
        if not np.isfinite(mask_sigma_mult) or mask_sigma_mult <= 0:
            raise ValueError("mask_sigma_mult must be finite and positive")
        self.size = int(size)
        self.sigma = float(radius_px) / 3 * float(mask_sigma_mult)
        self.visibility = float(visibility)
        self.normalize = bool(normalize)
        self.local_mean = bool(local_mean)
        self._y, self._x = np.mgrid[:self.size, :self.size]
        self._reference: tuple[float, float] | None = None

    def compose(self, target: ArrayLike, background: ArrayLike, positions_px: ArrayLike) -> NDArray[np.uint8]:
        target = _validated_image(target, "target", self.size)
        background = _validated_image(background, "background", self.size)
        positions = np.asarray(positions_px, dtype=np.float64)
        if (positions.ndim != 2 or positions.shape[1] != 2 or positions.shape[0] not in (1, 2)
                or not np.isfinite(positions).all()):
            raise ValueError("positions_px must contain one or two finite [x, y] pairs")
        background_weight = np.ones_like(background)
        target_contribution = np.zeros_like(target)
        for cx, cy in positions:
            distance_sq = (self._x - cx) ** 2 + (self._y - cy) ** 2
            mask = self.visibility * np.exp(-distance_sq / (2 * self.sigma ** 2))
            local_target = target
            if self.local_mean:
                region = distance_sq <= (3 * self.sigma) ** 2
                if region.any():
                    local_target = target.copy()
                    local_target[region] += background.mean() - target[region].mean()
            target_contribution += local_target * mask
            background_weight *= 1 - mask
        composite = background * background_weight + target_contribution
        if self.normalize:
            mean, std = float(composite.mean()), float(composite.std(ddof=1))
            if self._reference is None:
                self._reference = mean, std
            reference_mean, reference_std = self._reference
            if std > 0 and reference_std > 0:
                composite = (composite - mean) / std * reference_std + reference_mean
            else:
                composite = composite + (reference_mean - mean)
        # MATLAB round uses half away from zero; pixels are positive after clip.
        return np.floor(np.clip(composite, 1, 254) + 0.5).astype(np.uint8)
