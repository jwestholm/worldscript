#!/usr/bin/env python3
"""Kör med python3 integrations/skjutbana/kinect_door_selftest.py (ingen Kinect behövs)."""

import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import numpy as np

from kinect_lean import KinectLean, STEP, door_bounds


LEFT, RIGHT = 43, 101  # öppning vid sidan av kamerans mitt
MID = (LEFT + RIGHT) // 2


def background():
    bg = np.full((120, 160), 1200, dtype=np.uint16)
    bg[:, LEFT:RIGHT] = 3600
    bg[::11, LEFT:RIGHT:7] = 0  # glesa ogiltiga värden som i Kinectens djupbild
    return bg


def frame(bg, feet=None, head=None, *, slice_at=None, gap=0):
    person = np.zeros_like(bg, dtype=bool)
    if feet is not None:
        for y in range(25, 100):
            # Huvud, överkropp och ben. Huvudet kan flyttas utan att benen flyttas.
            weight = np.clip((65 - y) / 30, 0, 1)
            center = round(feet + (head - feet) * weight)
            radius = 5 if y < 35 else 10 if y < 75 else 7
            person[y, center - radius:center + radius] = True
    if slice_at is not None:
        bounds = slice(LEFT + gap, LEFT + gap + 6) if slice_at < 0 else slice(RIGHT - gap - 6, RIGHT - gap)
        person[46:60, bounds] = True
    person[:, :LEFT] = False   # karmarna skymmer personen
    person[:, RIGHT:] = False
    return full_size(np.where(person, 1950, bg).astype(np.uint16))


def full_size(image):
    return image.repeat(STEP, axis=0).repeat(STEP, axis=1)


class KinectDoorTest(unittest.TestCase):
    def setUp(self):
        self.bg = background()
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.path = Path(directory.name) / "door.npy"
        np.save(self.path, full_size(self.bg))

    def tracker(self, **kwargs):
        return KinectLean(bg_path=self.path, mode="door", **kwargs)

    def test_empty_and_center(self):
        k = self.tracker()
        self.assertEqual(door_bounds(full_size(self.bg)), (LEFT, RIGHT))
        self.assertIsNone(k.step(frame(self.bg)))
        self.assertEqual(k.step(frame(self.bg, MID, MID)), 0.0)
        self.assertFalse(k.hand_up)

    def test_lean_both_ways_with_feet_centered(self):
        for side in (-1, 1):
            with self.subTest(side=side):
                k = self.tracker()
                self.assertEqual(k.step(frame(self.bg, MID, MID)), 0.0)
                partial_lean = side * k.step(frame(self.bg, MID, MID + 10 * side))
                deep_lean = side * k.step(frame(self.bg, MID, MID + 16 * side))
                self.assertGreater(partial_lean, 0.0)
                self.assertLess(partial_lean, deep_lean)
                self.assertGreater(deep_lean, 0.60)
                self.assertLessEqual(deep_lean, 1.0)
                self.assertEqual(k.step(frame(self.bg, MID, MID)), 0.0)

    def test_half_hidden_and_head_lost_both_ways(self):
        for side, center in ((-1, LEFT), (1, RIGHT)):
            with self.subTest(side=side):
                k = self.tracker()
                # En person som börjar halvt bakom karmen ska också hittas.
                self.assertGreater(side * k.step(frame(self.bg, center, center)), 0.60)
                with patch("kinect_lean.time.monotonic", side_effect=[k.at + 0.2, k.at + 0.4]):
                    self.assertGreater(side * k.step(frame(self.bg, slice_at=side, gap=3)), 0.60)
                    self.assertGreater(side * k.step(frame(self.bg, slice_at=side, gap=3)), 0.60)
                self.assertFalse(k.hand_up)
                self.assertEqual(k.step(frame(self.bg, MID, MID)), 0.0)

    def test_short_loss_expires_and_side_can_change(self):
        with patch("kinect_lean.time.monotonic", side_effect=[10.0, 10.1, 10.4, 10.5, 10.6]):
            k = self.tracker()
            self.assertLess(k.step(frame(self.bg, LEFT, LEFT)), -0.60)
            self.assertLess(k.step(frame(self.bg)), -0.60)
            self.assertIsNone(k.step(frame(self.bg)))
            self.assertGreater(k.step(frame(self.bg, RIGHT, RIGHT)), 0.60)
            self.assertEqual(k.step(frame(self.bg, MID, MID)), 0.0)

    def test_hysteresis_at_center_and_mirror(self):
        k = self.tracker(mirror=True)
        near = frame(self.bg, MID + 6, MID + 6)
        self.assertEqual(k.step(near), 0.0)
        self.assertLess(k.step(frame(self.bg, RIGHT, RIGHT)), -0.60)
        self.assertLess(k.step(near), 0.0)
        self.assertEqual(k.step(frame(self.bg, MID, MID)), 0.0)

    def test_manual_bounds_and_missing_calibration(self):
        flat = np.full_like(self.bg, 3600)
        np.save(self.path, full_size(flat))
        with self.assertRaisesRegex(ValueError, "hittade inte två dörrkanter"):
            self.tracker()
        k = self.tracker(door_edges_px=(LEFT * STEP, RIGHT * STEP))
        self.assertIsNone(k.step(frame(flat)))
        self.assertEqual(k.step(frame(flat, MID, MID)), 0.0)
        with self.assertRaisesRegex(ValueError, "kräver en kalibrerad tom dörr"):
            KinectLean(bg_path=self.path.with_name("missing.npy"), mode="door")


if __name__ == "__main__":
    unittest.main()
