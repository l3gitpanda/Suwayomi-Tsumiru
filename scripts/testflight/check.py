"""Checks the Apple key, the app ID and the app record. Prints the team's ID and changes nothing.

With an argument, only writes the key there as a proper .p8 file.
"""
import json, os, re, sys, time, urllib.error, urllib.parse, urllib.request


def stop(text):
    sys.exit(f"::error::{text}")


def secret(name):
    return os.environ.get(name, "").strip() or stop(f"The secret {name} is missing.")


def key():
    # Works however the line breaks were pasted.
    body = re.sub(r"-----[A-Z ]+-----|\\n|\s", "", secret("ASC_KEY"))
    lines = "\n".join(re.findall(".{1,64}", body))
    return f"-----BEGIN PRIVATE KEY-----\n{lines}\n-----END PRIVATE KEY-----\n"


def main():
    if len(sys.argv) > 1:
        with open(sys.argv[1], "w") as file:
            file.write(key())
        return
    import jwt
    now = int(time.time())
    claims = {"iss": secret("ASC_ISSUER_ID"), "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
    try:
        token = jwt.encode(claims, key(), "ES256", {"kid": secret("ASC_KEY_ID")})
    except Exception:
        stop("ASC_KEY isn't the text of a .p8 file.")

    def ask(path, field):
        query = urllib.parse.urlencode({field: os.environ["BUNDLE"], "limit": 200})
        request = urllib.request.Request(f"https://api.appstoreconnect.apple.com/v1/{path}?{query}", headers={"Authorization": f"Bearer {token}"})
        try:
            with urllib.request.urlopen(request, timeout=30) as answer:
                return json.load(answer)["data"]
        except urllib.error.HTTPError as error:
            stop(f"Apple refused the key ({error.code}). 401 means a wrong key, 403 a missing role or an unsigned agreement.")

    bundle = os.environ["BUNDLE"]
    ids = [i for i in ask("bundleIds", "filter[identifier]") if i["attributes"]["identifier"] == bundle]
    if not ids:
        stop(f"The app ID {bundle} isn't registered.")
    if not any(a["attributes"]["bundleId"] == bundle for a in ask("apps", "filter[bundleId]")):
        stop(f"App Store Connect has no app for {bundle}.")
    print(ids[0]["attributes"]["seedId"])


main()
