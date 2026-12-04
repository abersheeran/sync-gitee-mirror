#!/usr/bin/env python3
import argparse
import os
import sys
from urllib.parse import quote

import requests


def main():
    parser = argparse.ArgumentParser(description="Ensure a Gitee repository exists")
    parser.add_argument("--url", "-u", required=True)
    parser.add_argument("--passcode", "-p", default=os.getenv("INPUT_GITEETOKEN"))
    parser.add_argument("--reponame", "-r", required=True)
    parser.add_argument("--owner", required=True)
    args = parser.parse_args()
    if not args.passcode:
        sys.exit("Gitee token is required")

    repo_url = "https://gitee.com/api/v5/repos/{}/{}".format(
        quote(args.owner, safe=""), quote(args.reponame, safe="")
    )
    params = {"access_token": args.passcode}
    try:
        response = requests.get(repo_url, params=params, timeout=30)
        if response.status_code == 200:
            print("Gitee repository exists.")
            return
        if response.status_code != 404:
            sys.exit(f"Gitee repository lookup failed: HTTP {response.status_code}")

        response = requests.post(
            args.url,
            json={
                "access_token": args.passcode,
                "name": args.reponame,
                "private": True,
                "has_issues": True,
                "has_wiki": True,
                "can_comment": True,
            },
            timeout=30,
        )
        if response.status_code not in (201, 200, 422):
            sys.exit(f"Gitee repository creation failed: HTTP {response.status_code}")

        # Verify the intended owner/path, including concurrent creation.
        response = requests.get(repo_url, params=params, timeout=30)
        if response.status_code != 200:
            sys.exit(f"Gitee repository verification failed: HTTP {response.status_code}")
        print("Gitee repository verified.")
    except requests.RequestException:
        # Exception strings may contain the access token in the request URL.
        sys.exit("Gitee API request failed")


if __name__ == "__main__":
    main()
