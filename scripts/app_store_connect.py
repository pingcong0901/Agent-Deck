"""Finds this app in App Store Connect and prepares the upload.

Reads the API key from the environment, writes it to $RUNNER_TEMP/AuthKey.p8 and
adds BUNDLE_ID and TEAM_ID to $GITHUB_ENV. Logs are public, so only this app's own
bundle ID is ever printed. Standard library and openssl only.
"""
import base64, json, os, re, subprocess, sys, textwrap, time
import urllib.error, urllib.parse, urllib.request

API = "https://api.appstoreconnect.apple.com/v1/"


def fail(message):
    print(f"::error::{message}")
    sys.exit(1)


def normalize_key(text):
    """Accepts the .p8 text even when the line breaks or the header got lost."""
    body = re.sub(r"-----[A-Z ]+-----|\\n|\s", "", text)
    try:
        decoded = base64.b64decode(body, validate=True)
    except ValueError:
        fail("APP_STORE_CONNECT_P8 is not the text of a .p8 file.")
    if decoded.startswith(b"-----BEGIN"):
        return normalize_key(decoded.decode())
    return "-----BEGIN PRIVATE KEY-----\n" + "\n".join(textwrap.wrap(body, 64)) + "\n-----END PRIVATE KEY-----\n"


def b64url(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def raw_signature(der):
    """DER (r, s) to the fixed 64 bytes that ES256 tokens use."""
    parts, at = [], 2
    for _ in range(2):
        size = der[at + 1]
        parts.append(int.from_bytes(der[at + 2 : at + 2 + size], "big").to_bytes(32, "big"))
        at += 2 + size
    return b"".join(parts)


def make_token(key_path, key_id, issuer):
    now = int(time.time())
    head = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    claims = {"iss": issuer, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
    message = ".".join(b64url(json.dumps(part).encode()) for part in (head, claims))
    signed = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key_path], input=message.encode(), capture_output=True)
    if signed.returncode:
        fail("APP_STORE_CONNECT_P8 could not be read as a private key.")
    return message + "." + b64url(raw_signature(signed.stdout))


def get(token, path, **query):
    request = urllib.request.Request(API + path + "?" + urllib.parse.urlencode(query), headers={"Authorization": "Bearer " + token})
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return json.load(response)["data"]
    except urllib.error.HTTPError as error:
        reason = {401: "Apple rejected the key. Check that the key ID, issuer ID and .p8 belong together.", 403: "The API key has no permission for this. It needs the Admin role, and any pending Apple agreement must be accepted."}
        fail(reason.get(error.code, f"App Store Connect answered {error.code} for {path}."))


def print_builds(token, app_id):
    builds = get(token, "builds", **{"filter[app]": app_id, "sort": "-uploadedDate", "limit": 5})
    if not builds:
        print("Builds: none visible yet")
    for build in builds:
        about = build["attributes"]
        beta = get(token, f"builds/{build['id']}/buildBetaDetail")["attributes"]
        groups = get(token, "betaGroups", **{"filter[builds]": build["id"]})
        print(f"Build {about['version']}: {about['processingState']}, internal {beta['internalBuildState']}, external {beta['externalBuildState']}, groups {len(groups)}, expired {about['expired']}")
    # Counts and states only: names and addresses must not reach the public log.
    for number, group in enumerate(get(token, "betaGroups", **{"filter[app]": app_id, "limit": 50}), 1):
        about = group["attributes"]
        testers = get(token, f"betaGroups/{group['id']}/betaTesters", limit=200)
        states = [str(tester["attributes"].get("state")) for tester in testers]
        kind = "internal" if about["isInternalGroup"] else "external"
        print(f"Group {number}: {kind}, all builds {about.get('hasAccessToAllBuilds')}, testers {len(testers)}, states {states}")
    for build in builds[:1]:
        print(f"Minimum iOS: {build['attributes'].get('minOsVersion')}")


def main():
    names = ("APP_STORE_CONNECT_KEY_ID", "APP_STORE_CONNECT_ISSUE_ID", "APP_STORE_CONNECT_P8")
    missing = [name for name in names if not os.environ.get(name, "").strip()]
    if missing:
        fail("Missing repository secret: " + ", ".join(missing))
    key_id, issuer, key = (os.environ[name].strip() for name in names)

    key_path = os.path.join(os.environ["RUNNER_TEMP"], "AuthKey.p8")
    with open(os.open(key_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as file:
        file.write(normalize_key(key))
    token = make_token(key_path, key_id, issuer)

    wanted = os.environ["DEFAULT_BUNDLE_ID"]
    apps = [{**app["attributes"], "id": app["id"]} for app in get(token, "apps", limit=200)]
    print("Apple accepted the API key.")
    match = [a for a in apps if a["bundleId"] == wanted] or [
        a for a in apps if re.sub(r"[^a-z]", "", a["name"].lower()).startswith("agentdeck")
    ]
    registered = {b["attributes"]["identifier"]: b["attributes"]["seedId"] for b in get(token, "bundleIds", limit=200)}
    if not match:
        state = "is registered" if wanted in registered else "is not registered yet"
        fail(f"No Agent Deck app in App Store Connect. The bundle ID {wanted} {state}.")
    bundle_id = match[0]["bundleId"]
    if "--status" in sys.argv:
        print_builds(token, match[0]["id"])
        return
    if bundle_id not in registered:
        fail(f"The bundle ID {bundle_id} was not found in the developer account.")
    team_id = registered[bundle_id]
    print(f"::add-mask::{team_id}")
    print(f"App found: {bundle_id}")
    with open(os.environ["GITHUB_ENV"], "a") as file:
        file.write(f"BUNDLE_ID={bundle_id}\nTEAM_ID={team_id}\n")


if __name__ == "__main__":
    main()
