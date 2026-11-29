"""GitHub + Vault helpers, shared by the UI and the TTL reaper."""
import base64
import os
from datetime import datetime, timezone

import requests
import yaml

GITHUB_REPO = os.environ["GITHUB_REPO"]              # e.g. TomerBahar22/Platform_Engineer
GITHUB_TOKEN = os.environ["GITHUB_TOKEN"]            # fine-grained, Contents: read & write
GITHUB_BRANCH = os.environ.get("GITHUB_BRANCH", "main")
ENVS_DIR = os.environ.get("ENVS_DIR", "gitops/envs")

VAULT_ADDR = os.environ.get("VAULT_ADDR", "http://vault.vault.svc:8200")
VAULT_ROLE = os.environ.get("VAULT_ROLE", "webui")
VAULT_JWT_PATH = os.environ.get("VAULT_JWT_PATH", "/var/run/secrets/vault/token")

GH_URL = f"https://api.github.com/repos/{GITHUB_REPO}/contents"
GH_HEADERS = {"Authorization": f"Bearer {GITHUB_TOKEN}", "Accept": "application/vnd.github+json"}


# ---------- GitHub ----------
def _gh(method, path, **kwargs):
    return requests.request(method, f"{GH_URL}/{path}", headers=GH_HEADERS, timeout=10, **kwargs)


def get_values(name):
    """Return (values dict, file sha) or (None, None) if the env doesn't exist."""
    r = _gh("GET", f"{ENVS_DIR}/{name}/values.yaml", params={"ref": GITHUB_BRANCH})
    if r.status_code == 404:
        return None, None
    r.raise_for_status()
    body = r.json()
    return yaml.safe_load(base64.b64decode(body["content"])), body["sha"]


def list_envs():
    r = _gh("GET", ENVS_DIR, params={"ref": GITHUB_BRANCH})
    if r.status_code == 404:                         # no envs folder yet
        return []
    r.raise_for_status()
    envs = []
    for item in r.json():
        if item["type"] == "dir":
            values, _ = get_values(item["name"])
            if values:
                envs.append(values)
    return envs


def write_values(values):
    content = yaml.safe_dump(values, sort_keys=False).encode()
    r = _gh("PUT", f"{ENVS_DIR}/{values['name']}/values.yaml", json={
        "message": f"create env {values['name']}",
        "content": base64.b64encode(content).decode(),
        "branch": GITHUB_BRANCH,
    })
    r.raise_for_status()


def delete_values(name):
    _, sha = get_values(name)
    if not sha:
        return
    r = _gh("DELETE", f"{ENVS_DIR}/{name}/values.yaml", json={
        "message": f"delete env {name}", "sha": sha, "branch": GITHUB_BRANCH,
    })
    r.raise_for_status()


# ---------- Vault ----------
def _vault_token():
    """Log in with this pod's ServiceAccount token (audience: vault)."""
    with open(VAULT_JWT_PATH) as f:
        jwt = f.read()
    r = requests.post(f"{VAULT_ADDR}/v1/auth/kubernetes/login",
                      json={"role": VAULT_ROLE, "jwt": jwt}, timeout=10)
    r.raise_for_status()
    return r.json()["auth"]["client_token"]


def vault_put(name, data):
    r = requests.post(f"{VAULT_ADDR}/v1/secret/data/envs/{name}",
                      headers={"X-Vault-Token": _vault_token()},
                      json={"data": data}, timeout=10)
    r.raise_for_status()


def vault_delete(name):
    r = requests.delete(f"{VAULT_ADDR}/v1/secret/metadata/envs/{name}",   # metadata = all versions
                        headers={"X-Vault-Token": _vault_token()}, timeout=10)
    if r.status_code not in (204, 404):
        r.raise_for_status()


# ---------- shared ----------
def delete_env(name):
    delete_values(name)    # Git first: Argo CD removes the env
    vault_delete(name)     # then its secrets


def parse_time(value):
    """expiresAt may load as a string or a datetime, depending on quoting."""
    if isinstance(value, datetime):
        return value if value.tzinfo else value.replace(tzinfo=timezone.utc)
    return datetime.fromisoformat(str(value).replace("Z", "+00:00"))
