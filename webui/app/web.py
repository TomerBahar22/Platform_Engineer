from datetime import datetime, timedelta, timezone

from flask import Flask, redirect, render_template, request

from app import core

app = Flask(__name__)


def parse_lines(text):
    """'KEY=VALUE' lines -> dict."""
    result = {}
    for line in text.splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            result[key.strip()] = value.strip()
    return result


@app.route("/healthz")
def healthz():
    return "ok"


@app.route("/")
def index():
    envs = core.list_envs()
    error = request.args.get("error")
    return render_template("index.html", envs=envs, error=error)


@app.route("/create", methods=["POST"])
def create():
    name = request.form["name"].strip().lower()

    if core.get_values(name)[0]:
        return redirect(f"/?error=env {name} already exists")

    expires = datetime.now(timezone.utc) + timedelta(hours=int(request.form["ttl"]))
    secrets = parse_lines(request.form["secrets"])

    values = {
        "name": name,
        "owner": request.form["owner"],
        "expiresAt": expires.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "image": request.form["image"],
        "port": int(request.form["port"]),
        "network": request.form["network"],
        "env": parse_lines(request.form["env"]),
        "secrets": {"enabled": bool(secrets)},
        "db": {"enabled": "db" in request.form, "type": "postgres"},
    }

    # secrets go to Vault first, so they exist when the env starts
    if secrets:
        core.vault_put(name, secrets)
    core.write_values(values)

    return redirect("/")


@app.route("/delete/<name>", methods=["POST"])
def delete(name):
    core.delete_env(name)
    return redirect("/")
