"""Synthetic residual hours at 14 C. No inference of harvest age from RGB."""
from math import exp
from .config import RATE_COEFFICIENT

REFERENCE_HOURS = 24 * 159.86 * exp(-RATE_COEFFICIENT * 14)
# At rank r, remaining green life at departure = offset + span*r.
# Negative hours indicate fruit already transitioning before dispatch.
PROFILES = {"preventive": (8., 600.), "adaptive": (-32., 180.), "emergency": (-40., 160.)}


def initial_hours(scene, rank):
    offset, span = PROFILES[scene]
    return offset + span*rank


def remaining(scene, exposure):
    """Median among still-green members of the simulated continuous cohort."""
    low, span = PROFILES[scene]
    high = low+span
    if exposure >= high:
        return None
    return (max(low, exposure)+high)/2 - exposure

