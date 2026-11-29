import os
import re
from datetime import datetime, timedelta, timezone

import requests
from flask import Flask, redirect, render_template_string, request

from app import core

app = Flask(__name__)
DOMAIN = os.environ.get("DOMAIN", "tomerbahar.click")

NAME_RE = re.compile(r"^[a-z]([a-z0-9-]{0,18}[a-z0-9])?$")      # DNS label, max 20 chars
KEY_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")                 # valid env var name
RESERVED = {"default", "kube-system", "kube-public", "kube-node-lease", "argocd", "platform",
            "vault", "vault-secrets-operator", "external-dns", "cnpg-system"}

PAGE = """
<!doctype html>
<title>Dev Environments</title>
<style>body{font-family:sans-serif;max-width:900px;margin:2rem auto}
table{border-collapse:collapse;width:100%}td,th{border:1px solid #ccc;padding:6px;text-align:left}
label{display:block;margin-top:8px}.err{color:#b00}</style>

<h1>Dev Environments</h1>
{% if error %}<p class="err">{{ error }}</p>{% endif %}

<table>
  <tr><th>Name</th><th>Owner</th><th>Image</th><th>Network</th><th>DB</th><th>Expires (UTC)</th><th></th></tr>
  {% for e in envs %}
  <tr>
    <td>{% if e.network == 'ingress' %}<a href="http://{{ e.name }}.{{ domain }}">{{ e.name }}</a>{% else %}{{ e.name }}{% endif %}</td>
    <td>{{ e.owner }}</td><td>{{ e.image }}</td><td>{{ e.network }}</td>
    <td>{{ 'postgres' if e.db and e.db.enabled else '-' }}</td><td>{{ e.expiresAt }}</td>
    <td><form method="post" action="/envs/{{ e.name }}/delete"><button>Delete</button></form></td>
  </tr>
  {% else %}<tr><td colspan="7">No environments</td></tr>{% endfor %}
</table>

<h2>Create environment</h2>
<form method="post" action="/envs">
  <label>Name <input name="name" required placeholder="my-app"></label>
  <label>Owner <input name="owner" required></label>
  <label>Image <input name="image" required placeholder="nginx:1.27"></label>
  <label>Port <input name="port" type="number" value="80" min="1" max="65535"></label>
  <label>Network
    <select name="network"><option>internal</option><option>ingress</option><option>none</option></select></label>
  <label>Database
    <select name="db"><option value="">none</option><option>postgres</option></select></label>
  <label>TTL (hours) <input name="ttl" type="number" value="8" min="1" max="72"></label>
  <label>Env vars (KEY=VALUE per line)<br><textarea name="env" rows="3" cols="50"></textarea></label>
  <label>Secrets (KEY=VALUE per line, stored in Vault)<br><textarea name="secrets" rows="3" cols="50"></textarea></label>
  <p><button>Create</button></p>
</form>
"""


def parse_kv(text):
    out = {}
    for line in text.splitlines():
        if "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        if not KEY_RE.match(key):
            raise ValueError(f"invalid variable name: {key}")
        out[key] = value.strip()
    return out


@app.get("/healthz")
def healthz():
    return "ok"


@app.get("/")
def index():
    return render_template_string(PAGE, envs=core.list_envs(), domain=DOMAIN,
                                  error=request.args.get("error"))


@app.post("/envs")
def create():
    f = request.form
    name = f["name"].strip()
    try:
        if not NAME_RE.match(name) or name in RESERVED:
            raise ValueError("name must be lowercase letters, digits and '-', max 20 chars")
        if f["network"] not in ("none", "internal", "ingress"):
            raise ValueError("invalid network")
        ttl = int(f["ttl"])
        if not 1 <= ttl <= 72:
            raise ValueError("TTL must be 1-72 hours")
        env, secrets = parse_kv(f.get("env", "")), parse_kv(f.get("secrets", ""))
        if core.get_values(name)[0]:
            raise ValueError(f"env '{name}' already exists")

        expires = datetime.now(timezone.utc) + timedelta(hours=ttl)
        values = {
            "name": name,
            "owner": f["owner"].strip(),
            "expiresAt": expires.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "image": f["image"].strip(),
            "port": int(f["port"]),
            "network": f["network"],
            "env": env,
            "secrets": {"enabled": bool(secrets)},
            "db": {"enabled": f.get("db") == "postgres", "type": "postgres"},
        }
        if secrets:
            core.vault_put(name, secrets)   # Vault BEFORE Git, so VSO finds them on first sync
        core.write_values(values)
    except (ValueError, requests.HTTPError) as e:
        return redirect(f"/?error={e}")
    return redirect("/")


@app.post("/envs/<name>/delete")
def delete(name):
    try:
        core.delete_env(name)
    except requests.HTTPError as e:
        return redirect(f"/?error={e}")
    return redirect("/")
