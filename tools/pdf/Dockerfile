# Throwaway toolchain for the PDF test files, so nothing is installed on the
# host. Versions are pinned: a Typst upgrade can change the tag tree, and the
# expected results in docs/PDF-TEST-FILES.md depend on it.
FROM python:3.12-slim-bookworm
RUN apt-get update \
 && apt-get install -y --no-install-recommends fonts-liberation2 fonts-jetbrains-mono \
 && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir typst==0.15.2 pikepdf==10.18.4
