# Setup questionnaire

`bin/ask questionnaire` writes this file from `shared/answers.tsv`, so a change goes in the schema, not here. Answer every question at once, then record the answers with `bin/ask setup FIELD=value…`, which writes `setup/answers.env`. In a default, `{{FIELD}}` stands for that field's answer.

1. Which GitHub account or organization will own the repositories? (`OWNER`, owner; default `Okja-Engineering`)
2. Which directory, outside the workspace, holds the targets? (`TARGET_ROOT`, path; default `~/Development/{{OWNER}}`)
3. Who holds the copyright in a repository with no licence? (`COPYRIGHT_HOLDER`, text; default `{{OWNER}}`)
4. Who are a repository's deciders, by name, separated by commas? (`DECIDERS`, list; no default)
5. Where do code of conduct reports go: an https:// URL or an email address? (`COC_CONTACT`, email-or-url; default `not yet set`)
6. Where is this workspace on GitHub, as https://github.com/OWNER/REPOSITORY? (`WORKSPACE_URL`, url; default `https://github.com/Okja-Engineering/repo-scaffolder`)
7. Who makes each repository's first commit, as Name <address>, the address at users.noreply.github.com or ending .invalid? (`COMMIT_IDENTITY`, identity; default `{{OWNER}} <{{OWNER}}@users.noreply.github.com>`)
