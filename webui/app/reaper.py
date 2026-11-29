"""TTL reaper: delete every env whose expiresAt has passed. Safe to run any number of times."""
from datetime import datetime, timezone

from app import core


def main():
    now = datetime.now(timezone.utc)
    for env in core.list_envs():
        expires = env.get("expiresAt")
        if expires and core.parse_time(expires) <= now:
            print(f"deleting expired env {env['name']} (expired {expires})", flush=True)
            core.delete_env(env["name"])


if __name__ == "__main__":
    main()
