"""Keep shipped documents local and link other chapters to the source revision."""

from pathlib import Path
import re
from shutil import copyfile
import sys

revision, directory, *files = sys.argv[1:]
repository = f"https://github.com/frankhildebrandt/hyprmac/blob/{revision}"


def local_link(match):
    path = (Path("Docs") / match[1]).resolve(strict=True).relative_to(Path.cwd())
    target = path.name if str(path) in files else f"{repository}/{path}"
    return f"]({target}"


for source in map(Path, files):
    target = Path(directory) / source.name
    if source.suffix == ".md":
        guide = re.sub(r"\]\(([^):#\s]+)(?=[)#])", local_link, source.read_text(encoding="utf-8"))
        target.write_text(guide, encoding="utf-8")
    else:
        copyfile(source, target)
