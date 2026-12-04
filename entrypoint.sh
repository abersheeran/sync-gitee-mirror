#!/bin/bash
set -euo pipefail

: "${INPUT_TOKEN:?GitHub token is required}"
: "${INPUT_GITEETOKEN:?Gitee token is required}"
: "${GITHUB_REPOSITORY:?GitHub repository is required}"

python3 -m venv ~/py_envs
source ~/py_envs/bin/activate
python3 -m pip install -r /py-scripts/requirements.txt

git lfs install

workdir=$(mktemp -d)
trap 'rm -rf -- "$workdir"' EXIT
cd "$workdir"
git init
git remote add origin "https://github.com/${GITHUB_REPOSITORY}.git"
github_auth=$(printf '%s' "x-access-token:${INPUT_TOKEN}" | base64 -w 0)
echo "::add-mask::$github_auth"
git -c "http.https://github.com/.extraheader=AUTHORIZATION: basic $github_auth" fetch --tags origin '+refs/heads/*:refs/heads/*' --update-head-ok
unset github_auth

if [[ -z "$(git for-each-ref --format='%(refname)' refs/heads/)" ]]; then
  echo "ERROR: No source branches found."
  exit 1
fi

_owner=${GITHUB_REPOSITORY%%/*}
_repo_name=${GITHUB_REPOSITORY#*/}
_real_gitee_user=${INPUT_GITEEUSER:-$_owner}
_real_gitee_repo=${INPUT_GITEEREPO:-$_repo_name}
echo "Backing up ${GITHUB_REPOSITORY} to ${_real_gitee_user}/${_real_gitee_repo}"

# Existing repositories are reused; create only when needed.
python3 /py-scripts/http_utils.py --url "https://gitee.com/api/v5/user/repos" --reponame "$_real_gitee_repo" --owner "$_real_gitee_user"

git remote add gitee "https://gitee.com/${_real_gitee_user}/${_real_gitee_repo}.git"
gitee_auth=$(printf '%s' "${_real_gitee_user}:${INPUT_GITEETOKEN}" | base64 -w 0)
echo "::add-mask::$gitee_auth"
git -c "http.https://gitee.com/.extraheader=AUTHORIZATION: basic $gitee_auth" push --all --force gitee
git -c "http.https://gitee.com/.extraheader=AUTHORIZATION: basic $gitee_auth" push --tags --force gitee

# Verify every local branch/tag exists remotely with the same object ID.
git for-each-ref --format='%(objectname)%09%(refname)' refs/heads/ refs/tags/ | LC_ALL=C sort > "$workdir/local-refs"
git -c "http.https://gitee.com/.extraheader=AUTHORIZATION: basic $gitee_auth" ls-remote --refs --heads --tags gitee | LC_ALL=C sort > "$workdir/remote-refs"
unset gitee_auth
comm -23 "$workdir/local-refs" "$workdir/remote-refs" > "$workdir/missing-refs"
if [[ -s "$workdir/missing-refs" ]]; then
  echo "ERROR: Remote reference verification failed:"
  cat "$workdir/missing-refs"
  exit 1
fi
echo "Backup completed; all source branches and tags verified."
