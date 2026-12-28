from math import isfinite
from .config import WEIGHTS


def clip(value):
    return max(0., min(1., value))


def evaluate(maturity, velocity, green_hours, hours_left, fruit, weights=WEIGHTS, buffer=48., reference=.02):
    if (len(weights)!=4 or any(not isfinite(v) or v<0 for v in weights)
            or abs(sum(weights)-1)>1e-8 or min(reference,buffer)<=0 or hours_left<0):
        raise ValueError("invalid risk parameters")
    if any(v is not None and not isfinite(v) for v in (maturity,velocity,green_hours,hours_left,fruit,buffer,reference)):
        raise ValueError("invalid observation")
    factors = dict(M=maturity, V=None if velocity is None else clip(velocity/reference),
                   G=None if green_hours is None else clip(1-green_hours/(hours_left+buffer)),
                   H=clip((fruit-14)/4))
    if maturity is not None and not 0<=maturity<=1:
        raise ValueError("invalid maturity")
    available=sum(w for w,v in zip(weights,factors.values()) if v is not None)
    shares={k: w/available if v is not None and available else 0.
            for w,(k,v) in zip(weights,factors.items())}
    contributions={k:shares[k]*v if v is not None else None for k,v in factors.items()}
    score=sum(v for v in contributions.values() if v is not None) if maturity is not None and available else None
    return dict(factors=factors,weights=shares,contributions=contributions,score=score,
                proposed_target=None if score is None else 14-.5*clip(score))

