from math import exp, isfinite

from .config import AIR_TAU_HOURS, FRUIT_TAU_HOURS, MAX_TARGET, MIN_TARGET
from .schemas import Temperatures


def advance(state: Temperatures, target, hours, *, cooling=True, heat_per_hour=0.0):
    """Supply air plus two coupled package lags. Gains are illustrative."""
    if not MIN_TARGET <= target <= MAX_TARGET:
        raise ValueError("invalid setpoint")
    if not isfinite(hours) or hours < 0 or not isfinite(heat_per_hour):
        raise ValueError("invalid interval or heat load")
    from .config import BOX_TAU, COOLING_GAIN, RESPIRATION_GAIN, Q10
    air, fruit = state.air, state.fruit
    box = state.box if state.box is not None else fruit
    from math import ceil
    steps = max(1,ceil(hours/.25))
    dt = hours/steps
    for _ in range(steps):
        if cooling:
            equilibrium = target + heat_per_hour*AIR_TAU_HOURS
            nxt = equilibrium + (air-equilibrium)*exp(-dt/AIR_TAU_HOURS)
        else:
            nxt = air + dt*heat_per_hour
        # Coupled lags with heat generated in the produce. Bounded Q10 domain.
        source = COOLING_GAIN*(air+nxt)/2 + (1-COOLING_GAIN)*fruit
        next_box = source + (box-source)*exp(-dt/BOX_TAU)
        respiration = RESPIRATION_GAIN*Q10**((min(30.,max(12.,fruit))-13)/10)
        steady = (box+next_box)/2 + FRUIT_TAU_HOURS*respiration
        fruit = steady + (fruit-steady)*exp(-dt/FRUIT_TAU_HOURS)
        box, air = next_box, nxt
    return Temperatures(air,fruit,box)
