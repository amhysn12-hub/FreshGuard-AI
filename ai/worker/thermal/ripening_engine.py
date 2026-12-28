"""Relative thermal exposure only. Does not predict actual shelf life."""
from math import exp, isfinite

from .config import RATE_COEFFICIENT


def equivalent_hours(fruit_c, hours):
    """Approximate exposure at 14 C using the interval mean fruit temperature."""
    if not isfinite(fruit_c) or not isfinite(hours) or hours < 0:
        raise ValueError("invalid exposure")
    return hours * exp(RATE_COEFFICIENT * (fruit_c - 14.0))

