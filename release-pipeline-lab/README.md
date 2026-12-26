# Jenkins CI/CD and Release Pipeline Lab

A practical Jenkins pipeline that demonstrates a gated software delivery lifecycle: validate a release version, install dependencies, lint, run unit tests, perform static security checks, build a Docker image, scan the image, and archive a versioned release bundle.

## Architecture

```text
Git checkout
   |
   v
Release version validation
   |
   v
Install -> Ruff lint -> Bandit scan -> Pytest
   |
   v
Docker build -> Trivy image scan
   |
   v
Versioned release manifest + archive
```

## Prerequisites

- Jenkins with Pipeline and JUnit plugins.
- A Linux agent labeled `linux-docker`.
- Python 3.12, Docker Engine, and Trivy installed on that agent.
- Git access to this repository configured in Jenkins.

The pipeline intentionally uses a dedicated Linux label because its shell steps require a POSIX shell and Docker CLI. Configure the label on a disposable or appropriately isolated build agent.

## Configure Jenkins

1. Create a Pipeline job configured as **Pipeline script from SCM**.
2. Select Git and configure this repository and the branch to build.
3. Set the Script Path to `release-pipeline-lab/Jenkinsfile`.
4. Ensure the agent has the prerequisites above.
5. Run with the default `RELEASE_VERSION=0.1.0`, or provide another semantic version such as `1.2.3`.

## Pipeline stages

| Stage | Purpose |
|---|---|
| Validate release version | Reject malformed release labels before work starts. |
| Checkout | Retrieve the selected Git revision. |
| Install dependencies | Create an isolated Python virtual environment. |
| Lint and security checks | Run Ruff and Bandit. |
| Unit tests | Run pytest and produce JUnit XML. |
| Build container | Build a non-root Python API image. |
| Scan container | Fail on HIGH or CRITICAL Trivy findings. |
| Package release metadata | Archive source inputs and a manifest with version, build, and commit. |

## Run locally

From this directory:

```sh
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements-dev.txt
ruff check .
bandit -r app
pytest -q
docker build -t release-pipeline-demo:local .
docker run --rm -p 8000:8000 release-pipeline-demo:local
```

Check `http://localhost:8000/healthz` for the health endpoint.

## Release and deployment boundaries

This lab builds and scans a local Docker image and archives a release bundle in Jenkins. It does **not** push to a registry, create Git tags, publish a GitHub Release, or deploy to a live environment. Those actions require environment-specific credentials, approvals, and release policy and are intentionally outside this demonstration.

The GitHub Actions workflow validates tests, lint, Bandit, Docker build, and filesystem configuration. Jenkins itself must be run in a configured Jenkins environment for an end-to-end controller/agent test.
