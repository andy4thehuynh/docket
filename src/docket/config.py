"""Connection settings, read from environment variables. Never hardcoded."""

from __future__ import annotations

import os
from collections.abc import Mapping
from dataclasses import dataclass


class ConfigError(RuntimeError):
    """Raised when required environment variables are missing."""


@dataclass(frozen=True, slots=True)
class Settings:
    connstr: str
    username: str
    password: str
    bucket: str = "docket"
    scope: str = "data"
    collection: str = "tasks"

    @property
    def keyspace(self) -> str:
        return f"`{self.bucket}`.`{self.scope}`.`{self.collection}`"


def load_settings(env: Mapping[str, str] | None = None) -> Settings:
    env = os.environ if env is None else env
    missing = [k for k in ("CB_CONNSTR", "CB_USERNAME", "CB_PASSWORD") if not env.get(k)]
    if missing:
        raise ConfigError(
            "Missing required environment variables: "
            + ", ".join(missing)
            + "\n\nDocket needs:\n"
            "  CB_CONNSTR   e.g. couchbase://mac-mini.tailnet-name.ts.net\n"
            "  CB_USERNAME  Couchbase user\n"
            "  CB_PASSWORD  Couchbase password\n"
            "  CB_BUCKET    optional, defaults to 'docket'"
        )
    return Settings(
        connstr=env["CB_CONNSTR"],
        username=env["CB_USERNAME"],
        password=env["CB_PASSWORD"],
        bucket=env.get("CB_BUCKET") or "docket",
    )
