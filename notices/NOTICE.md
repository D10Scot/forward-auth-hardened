# Notices for the forward-auth image

This image redistributes [traefik-forward-auth](https://github.com/ItalyPaleAle/traefik-forward-auth) (MIT, see `LICENSE.md`
in this directory) built from source.

- `third-party/` holds the licence, copyright and NOTICE files of every Go module linked into the binary, plus the Go
  runtime's BSD-3-Clause text (`third-party/golang-go/LICENSE`). Modules are under MIT, BSD-2-Clause, BSD-3-Clause,
  Apache-2.0 and similar permissive licences.
- `third-party-build/` holds the licence files of the npm packages used to build the embedded client assets (Tailwind CSS,
  the Tailwind CLI and Terser and their dependencies). Their output (CSS and JavaScript) is embedded in the binary.
  `client/package-lock.json` is the exact lockfile used.
- 15 of the 17 embedded SVG icons are from Font Awesome Free 6.7.2 (https://fontawesome.com), licensed
  [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The attribution comment is kept inside each SVG file, which is
  embedded unchanged in the binary.
- None of these licences is a copyleft licence, so there is no source-offer obligation. The corresponding source of this
  image is this repository plus the upstream tag named in the image labels.
- `smoke/config.yaml` is a test fixture with placeholder values. The image has no default configuration.
