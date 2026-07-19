"""Couchbase cluster connection with readable failure messages."""

from __future__ import annotations

from datetime import timedelta

from couchbase.auth import PasswordAuthenticator
from couchbase.cluster import Cluster
from couchbase.exceptions import (
    AuthenticationException,
    BucketNotFoundException,
    CouchbaseException,
    TimeoutException,
)
from couchbase.options import ClusterOptions, ClusterTimeoutOptions

from docket.config import Settings


class DbError(RuntimeError):
    """A connection/storage failure with a message fit for humans."""


def connect(settings: Settings) -> Cluster:
    opts = ClusterOptions(
        PasswordAuthenticator(settings.username, settings.password),
        timeout_options=ClusterTimeoutOptions(
            connect_timeout=timedelta(seconds=10),
            key_value_timeout=timedelta(seconds=5),
            query_timeout=timedelta(seconds=15),
        ),
    )
    try:
        cluster = Cluster(settings.connstr, opts)
        cluster.wait_until_ready(timedelta(seconds=10))
        cluster.bucket(settings.bucket)  # fail fast if the bucket is missing
    except AuthenticationException as exc:
        raise DbError(
            "Couchbase rejected the credentials in CB_USERNAME/CB_PASSWORD."
        ) from exc
    except BucketNotFoundException as exc:
        raise DbError(
            f"Bucket '{settings.bucket}' does not exist on the server. "
            "Set CB_BUCKET or create the bucket."
        ) from exc
    except TimeoutException as exc:
        raise DbError(
            f"Could not reach Couchbase at {settings.connstr} (timed out).\n"
            "Check that the server is running and that Tailscale is up "
            "(`tailscale status`)."
        ) from exc
    except CouchbaseException as exc:
        raise DbError(f"Failed to connect to Couchbase: {exc}") from exc
    return cluster
