def explain(reason, risk):
    """Stable codes for translation. Keep actual action separate from proposal."""
    terms=risk["contributions"]
    dominant=max(terms,key=lambda k:terms[k] or 0.)
    if not terms[dominant] or risk["score"] is None:
        dominant=None
    return dict(action=reason,dominant=dominant,override=reason in ("cold_guard","heat_emergency"))

