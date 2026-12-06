"""Environment variable helpers with a legacy-name fallback.

The product was renamed from ARTHIVIO to FinIntel. Existing installations and
service definitions may still export ``ARTHIVIO_*`` variables. New code reads
``FININTEL_*`` first and falls back to the legacy prefix so upgrades keep the
same database, backup folder, log folder and demo settings.
"""
from __future__ import annotations

import os


def get(name: str, default: str | None = None) -> str | None:
    """Return ``FININTEL_<name>``, then ``ARTHIVIO_<name>``, then *default*."""
    for prefix in ("FININTEL_", "ARTHIVIO_"):
        value = os.environ.get(prefix + name)
        if value is not None:
            return value
    return default
