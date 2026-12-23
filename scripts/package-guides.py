"""Keep shipped documents local and link other chapters to the source revision."""

from pathlib import Path
import re
from shutil import copyfile
import sys

revision, directory, *files = sys.argv[1:]
repository = f"https://github.com/frankhildebrandt/hyprmac/blob/{revision}"

# A code block, code within a line or the target of a link. Links in code are only examples.
pattern = re.compile(r"^(?P<fence>`{3,}).*?^(?P=fence)$|`[^`\n]+`|\]\((?P<link>[^):#\s]+)(?=[)#])", re.M | re.S)


def local_link(match):
    if not match["link"]:
        return match[0]
    path = (Path("Docs") / match["link"]).resolve(strict=True).relative_to(Path.cwd())
    target = path.name if str(path) in files else f"{repository}/{path}"
    return f"]({target}"


for source in map(Path, files):
    target = Path(directory) / source.name
    if source.suffix == ".md":
        guide = pattern.sub(local_link, source.read_text(encoding="utf-8"))
        target.write_text(guide, encoding="utf-8")
    else:
        copyfile(source, target)
