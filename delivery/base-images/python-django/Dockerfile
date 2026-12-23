# syntax=docker/dockerfile:1
# The python-django preset's base image: Python at its pinned python-slim, and the Procfile launcher as its
# entrypoint. An app builds on it (ARG BASE, FROM ${BASE}): it installs its requirements, copies its code and its
# Procfile into /app and compiles its bytecode at build, so nothing is written at start. The web runs the default
# process and the worker names its own (args: [worker]). lib-app runs every container as 65532 on a read-only root that
# writes only to /tmp; the image's user is 65532 too, so it runs the same under docker run, and an app's Dockerfile
# installs as root and returns to 65532:65532. The launcher is committed executable, a mode COPY keeps, so the image
# builds without BuildKit too.
ARG PYTHON=docker.io/library/python:3.15.3-slim-trixie@sha256:614f36057c9e5cc2d5e0f537d9e6986170e27bc010d05aefe969ab3e11da9f5f
FROM ${PYTHON}
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1
COPY procfile /usr/local/bin/procfile
WORKDIR /app
USER 65532:65532
ENTRYPOINT ["procfile"]
CMD ["web"]
