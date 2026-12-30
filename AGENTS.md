# WildSpark project notes

- Repository: https://github.com/uncle-bone/Wildspark (push directly to `main`).
- Release flow: bump `## Version:` in `Wildspark/WildSpark.toc`, add `.github/releases/v<version>.md`, update `README.md`, `Wildspark/README.txt` and `Wildspark/CHANGELOG.txt`, commit, push, then watch the release workflow and check the release and ZIP.
- Local install (do this with every build): after the release ZIP is published, run

  ```
  python .github/scripts/install_local_wildspark.py --version <version>
  ```

  This replaces `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\WildSpark` with the new release ZIP. With no `--version` the script installs the latest GitHub release; `--zip` installs from a local ZIP and `--addons-dir` uses another AddOns folder.
- Do not commit pre-existing untracked files.
