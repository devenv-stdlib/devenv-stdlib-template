# devenv-stdlib-template

A [Copier](https://copier.readthedocs.io/) template that scaffolds a **new
devenv-stdlib enabled project** - and keeps it updatable as the monorepo
structure evolves.

The generated project pins [devenv-stdlib](https://github.com/devenv-stdlib/devenv-stdlib)
as a Nix flake input. It never vendors stdlib code: presets, tools, linters,
policies and agent skills all arrive with the pin.

## Why Copier

devenv-stdlib is consumed two ways, and they solve different problems:

| Need | Mechanism |
| --- | --- |
| The framework at a locked revision | Flake pin (`devenv-stdlib`) in `devenv.yaml` / `devenv.lock` |
| A consistent project skeleton that can be updated | This Copier template |

Without a template, every new project re-copies `consumer-devenv.nix.example`,
`consumer-devenv.yaml.example` and the starter presets by hand, and drifts.
With it:

- `copier copy` asks once (languages, CI, starter presets, ...) and writes a
  coherent project: `devenv.nix` with `lib.devenv.load`, `devenv.yaml` with the
  pin and only the inputs your languages need, `devenv.local.nix`, optional CI,
  agent docs and starter presets.
- `copier update` re-renders the template and 3-way merges the result: template
  fixes flow in, your local edits stay. Answers live in `.copier-answers.yml`
  and can be changed on update (`copier update -d enable_ci=false`).
- The framework itself still moves by bumping the pin (`devenv update
  devenv-stdlib`), not by re-rendering.

## Quickstart

```bash
# in the devenv-stdlib shell (ships copier), or with copier installed:
copier copy gh:devenv-stdlib/devenv-stdlib-template my-project
cd my-project
git init --object-format=sha256 && git add . && git commit -m "chore: scaffold from template"
devenv shell        # first entry locks inputs into devenv.lock
```

New projects use SHA-256 for Git objects. If you generate the template into an
existing Git repository or a subdirectory of one, skip `git init`; the existing
repository keeps its object format and history.

From a local checkout of this template:

```bash
copier copy /path/to/devenv-stdlib-template my-project
```

Answer the questions (`--defaults` accepts every default, `-d key=value`
overrides one):

| Question | Default | Effect |
| --- | --- | --- |
| `project_name` | destination folder name, title-cased | README/flake description title |
| `project_slug` | slugified `project_name` | `devenv.local.nix` `name`, package slug |
| `project_description` | A devenv-stdlib enabled project. | README intro, flake description |
| `stdlib_ref` | `main` | Pins `github:devenv-stdlib/devenv-stdlib/<ref>` (tag or SHA) |
| `devenv_version` | `2.4.0` | `devenv` modules tag and `devenv.latestVersion` |
| `enable_python` / `python_min` | `true` / `3.14` | `languages.python` + `supported.python.min`; adds `nixpkgs-python` |
| `enable_rust` / `rust_min` | `false` / `1.100.1` | `languages.rust` + `supported.rust.*`; adds `rust-overlay` |
| `enable_go` / `go_min` | `false` / `1.27` | `languages.go` + `supported.go.min` |
| `enable_javascript` / `nodejs_min` | `false` / `26` | `languages.javascript` + `supported.javascript.*` |
| `enable_ci` | `true` | `.github/workflows/ci.yml` running `devenv test` |
| `enable_starter_presets` | `true` | `presets/starter/` enabled in `devenv.nix` |
| `enable_agent_docs` | `true` | `AGENTS.md` pointing agents at the stdlib skills |
| `enable_devcontainer` | `false` | `.devcontainer/devcontainer.json` |

Version defaults track non-EOL releases in the pin's
`modules/languages/catalog.json`; with the starter presets enabled, an EOL or
unknown version fails evaluation with the exact bound named.

## Updating a project

```bash
copier update                     # keep answers, merge template changes
copier update -d enable_ci=false  # change an answer (removes the workflow)
```

`copier update` needs the project to be git-tracked and clean, and the template
to be reachable at the `_src_path` recorded in `.copier-answers.yml` (a git URL
in real use; for local testing, run it from the directory the relative path was
recorded against). Conflicting hunks are written inline (`<<<<<<< before
updating` / `>>>>>>> after updating`) unless you pass `--conflict rej`.

To update a SHA-256 project, use Copier from the devenv-stdlib development
shell or install Copier 9.19.2 or later.

Keep updates merge-friendly: the template never writes timestamps, random ids
or other render-time junk, so every file is a clean 3-way merge between the old
render, the new render and your project.

## Layout

```text
.
├── copier.yml                 # questions, _subdirectory, _exclude, ...
├── template/                  # everything here is the generated project
│   ├── {{ _copier_conf.answers_file }}.jinja
│   ├── devenv.nix.jinja
│   ├── devenv.yaml.jinja
│   ├── devenv.local.nix.jinja
│   ├── flake.nix.jinja
│   ├── README.md.jinja
│   ├── AGENTS.md.jinja
│   ├── .gitignore.jinja
│   ├── .proselintrc.json
│   ├── commitlint.config.mjs
│   ├── .github/workflows/ci.yml.jinja
│   ├── .devcontainer/devcontainer.json.jinja
│   ├── presets/
│   │   ├── README.md.jinja
│   │   └── starter/{baseline,ci,languages,quality}.nix.jinja
│   └── tools/README.md.jinja
├── LICENSE
└── README.md
```

Conditional pieces are excluded with Jinja in `_exclude` (for example
`{% if not enable_ci %}.github{% endif %}`), so one template covers every
configuration without empty placeholder files.

## Testing the template locally

```bash
copier copy . /tmp/out --trust --defaults
copier copy . /tmp/out-all --trust --defaults \
  -d enable_rust=true -d enable_go=true -d enable_javascript=true
# then in /tmp/out: git init --object-format=sha256, commit,
# and copier update after editing the template
```

## License

See [LICENSE](LICENSE).
