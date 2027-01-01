from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from fnmatch import fnmatch

# ============================================================
# Build Configuration
# ============================================================

SOURCE_DIR = Path(__file__).resolve().parent
OUTPUT_DIR = SOURCE_DIR / "releases"
ZIP_ROOT_DIR = "Unsent's Toolbox NF Ver"

# ============================================================
# Exclude Configuration
# ============================================================

EXCLUDE_DIRS = {
    ".git",
    "releases",
    "NoBuildFiles",
    "神秘远古版本😈",
    "有用的小脚本",
    "__wiki",
    ".vscode",
}

EXCLUDE_FILES = {
    "scripts/KeySettingInterpreter.txt",
    "build_releases_zip.py",
    "README.md",
    "update_version.py",
    ".gitignore",
    ".luarc.json",
    ".utb_webhelper_status.json",
    ".utb_webhelper_request.json",
}

EXCLUDE_PATTERNS = {
    "*.nobuild",
    ".NoBuild_*",
}

# ============================================================
# .gitignore Loading
# ============================================================

def load_gitignore_rules():
    """
    读取 SOURCE_DIR 下的 .gitignore，返回其中的规则列表。
    每条规则为 (pattern, is_dir_only, is_negation)。
    忽略空行和 # 注释行。
    """
    gitignore_path = SOURCE_DIR / ".gitignore"
    rules = []

    if not gitignore_path.is_file():
        return rules

    for raw_line in gitignore_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()

        if not line or line.startswith("#"):
            continue

        is_negation = False
        if line.startswith("!"):
            is_negation = True
            line = line[1:].strip()
            if not line:
                continue

        is_dir_only = line.endswith("/")
        if is_dir_only:
            line = line.rstrip("/")

        # 去掉开头的斜杠（表示锚定到根目录）
        anchored = line.startswith("/")
        if anchored:
            line = line.lstrip("/")

        rules.append({
            "pattern": line,
            "dir_only": is_dir_only,
            "negation": is_negation,
            "anchored": anchored,
        })

    return rules


def match_gitignore_rule(relative_posix, is_dir, rule):
    """
    判断某个相对路径是否匹配单条 gitignore 规则。
    relative_posix: 相对 SOURCE_DIR 的 posix 路径
    is_dir: 该路径是否为目录
    """
    pattern = rule["pattern"]

    if rule["dir_only"] and not is_dir:
        return False

    # 锚定规则：只在根目录匹配
    if rule["anchored"]:
        return fnmatch(relative_posix, pattern)

    # 非锚定规则：可匹配任意层级
    # 先尝试整体匹配
    if fnmatch(relative_posix, pattern):
        return True

    # 再尝试匹配路径中的任意一段（gitignore 语义）
    parts = relative_posix.split("/")
    for i in range(len(parts)):
        sub_path = "/".join(parts[i:])
        if fnmatch(sub_path, pattern):
            return True
        if fnmatch(parts[i], pattern):
            return True

    return False


def is_excluded_by_gitignore(relative_posix, is_dir, gitignore_rules):
    """
    按 gitignore 规则判断是否排除。
    后出现的规则优先（支持 ! 取反）。
    """
    excluded = False

    for rule in gitignore_rules:
        if match_gitignore_rule(relative_posix, is_dir, rule):
            excluded = not rule["negation"]

    return excluded


# ============================================================
# Helper Functions
# ============================================================

def normalize_path(path):
    return path.as_posix()


def is_excluded(file_path, gitignore_rules):
    relative_path = file_path.relative_to(SOURCE_DIR)
    relative_posix = normalize_path(relative_path)

    # 精确文件排除
    if relative_posix in EXCLUDE_FILES:
        return True, "excluded file"

    # 文件名模式排除
    for pattern in EXCLUDE_PATTERNS:
        if fnmatch(file_path.name, pattern):
            return True, f"excluded by pattern: {pattern}"

    # 目录排除
    for part in relative_path.parts[:-1]:
        if part in EXCLUDE_DIRS:
            return True, f"excluded directory: {part}"

    # .gitignore 规则排除
    if is_excluded_by_gitignore(relative_posix, False, gitignore_rules):
        return True, "excluded by .gitignore"

    return False, ""


# ============================================================
# Version Input
# ============================================================

def ask_version():
    while True:
        version = input("请输入发布版本号: ").strip()

        if not version:
            print("[ERROR] 版本号不能为空。")
            continue

        if version.lower().startswith("v"):
            version = version[1:].strip()

        if not version:
            print("[ERROR] 版本号无效。")
            continue

        print()
        print(f"发布版本: v{version}")

        confirm = input("确认开始构建吗？[Y/N]: ").strip().lower()

        if confirm in ("y", "yes"):
            return version

        if confirm in ("n", "no"):
            print("已取消构建。")
            raise SystemExit(0)

        print("[ERROR] 请输入 Y 或 N。")
        print()


# ============================================================
# Build Release
# ============================================================

def build_release(version):
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    output_name = f"Unsent's Toolbox NF Ver v{version}.zip"
    output_path = OUTPUT_DIR / output_name

    output_relative = normalize_path(
        output_path.relative_to(SOURCE_DIR)
    )

    # 加载 .gitignore 规则
    gitignore_rules = load_gitignore_rules()

    files_added = 0
    files_excluded = 0
    excluded_list = []

    print()
    print("=" * 60)
    print("Unsent's Toolbox Release Builder")
    print("=" * 60)
    print()
    print(f"Version: v{version}")
    print(f"Source : {SOURCE_DIR}")
    print(f"Output : {output_path}")
    if gitignore_rules:
        print(f".gitignore rules loaded: {len(gitignore_rules)}")
    else:
        print(".gitignore rules loaded: 0 (none found)")
    print()

    if output_path.exists():
        print(f"[INFO] Removing old release: {output_path.name}")
        output_path.unlink()
        print()

    with ZipFile(
        output_path,
        "w",
        compression=ZIP_DEFLATED,
        compresslevel=9
    ) as archive:

        archive.writestr(f"{ZIP_ROOT_DIR}/", "")

        for file_path in SOURCE_DIR.rglob("*"):
            if not file_path.is_file():
                continue

            relative_path = file_path.relative_to(SOURCE_DIR)
            relative_posix = normalize_path(relative_path)

            if relative_posix == output_relative:
                files_excluded += 1
                excluded_list.append(
                    (relative_posix, "release output")
                )
                continue

            excluded, reason = is_excluded(file_path, gitignore_rules)

            if excluded:
                files_excluded += 1
                excluded_list.append(
                    (relative_posix, reason)
                )
                continue

            archive.write(
                file_path,
                arcname=f"{ZIP_ROOT_DIR}/{relative_posix}"
            )

            files_added += 1
            print(f"[ADD] {ZIP_ROOT_DIR}/{relative_posix}")

    # ========================================================
    # Build Summary
    # ========================================================

    print()
    print("=" * 60)
    print("Build Complete")
    print("=" * 60)
    print(f"Version        : v{version}")
    print(f"Files added    : {files_added}")
    print(f"Files excluded : {files_excluded}")
    print(f"Output         : {output_path}")
    print()

    if excluded_list:
        print("Excluded files:")
        for path, reason in excluded_list:
            print(f"  [SKIP] {path} ({reason})")
        print()

    # ========================================================
    # ZIP Integrity Test
    # ========================================================

    print("Testing ZIP integrity...")

    with ZipFile(output_path, "r") as archive:
        bad_file = archive.testzip()

    if bad_file is None:
        print("[OK] ZIP integrity test passed.")
    else:
        print(f"[ERROR] ZIP integrity test failed: {bad_file}")
        return False

    print()
    print(f"Release ZIP: {output_path}")

    return True


# ============================================================
# Main
# ============================================================

if __name__ == "__main__":
    try:
        version = ask_version()
        success = build_release(version)

    except Exception as error:
        print()
        print("=" * 60)
        print("BUILD FAILED")
        print("=" * 60)
        print(f"{type(error).__name__}: {error}")
        raise

    if not success:
        raise SystemExit(1)