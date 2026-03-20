#!/bin/bash
# ==============================================================================
# Redmine RHEL7 オフラインインストーラー ビルドスクリプト
# ==============================================================================
# 【実行環境】 インターネット接続できる RHEL7 / CentOS7 マシン
# 【目的】     全パッケージを収集し、単一の redmine_rhel7.run を生成する
#
# 【使い方】
#   bash build_runfile.sh
#   → redmine_rhel7.run が生成される
#   → このファイルをオフラインサーバに転送して実行する
#
# 【要件】
#   - yum が使える (rpm収集に利用)
#   - curl が使える
#   - tar, gzip が使える
# ==============================================================================
set -euo pipefail

# ---- 設定値 ----
REDMINE_VERSION="5.1.4"
RUBY_VERSION="2.7.8"    # RHEL7はOpenSSL 1.0.2のためRuby 2.7系を使用
WORK_DIR=$(mktemp -d /tmp/redmine_build_XXXXXX)
OUTPUT_RUN="$(pwd)/redmine_rhel7.run"

# ---- カラー出力 ----
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; BLUE='\033[0;34m'; NC='\033[0m'
log()    { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()   { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()  { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }
header() { echo -e "\n${BLUE}===== $* =====${NC}"; }

trap 'log "一時ディレクトリを削除中: $WORK_DIR"; rm -rf "$WORK_DIR"' EXIT

mkdir -p "$WORK_DIR"/{rpms,ruby,gems,redmine,mariadb,installer}

# ==============================================================================
# 1. MariaDB リポジトリ設定 (ダウンロード用)
# ==============================================================================
setup_mariadb_repo() {
    header "MariaDB リポジトリ設定"
    cat > /etc/yum.repos.d/mariadb-build.repo << 'EOF'
[mariadb-build]
name=MariaDB 10.11 for RHEL7
baseurl=https://downloads.mariadb.com/MariaDB/mariadb-10.11/yum/rhel7-amd64
gpgkey=https://downloads.mariadb.com/MariaDB/RPM-GPG-KEY-MariaDB
gpgcheck=1
enabled=1
EOF
    yum makecache fast --disablerepo='*' --enablerepo='mariadb-build' 2>/dev/null || \
        warn "MariaDB リポジトリのキャッシュ更新に失敗しました"
}

# ==============================================================================
# 2. RPMパッケージ収集
# ==============================================================================
collect_rpms() {
    header "RPMパッケージ収集"

    # 基本開発ツール・依存ライブラリ
    BASE_PKGS=(
        gcc gcc-c++ make autoconf automake libtool
        zlib zlib-devel openssl openssl-devel
        readline readline-devel libffi libffi-devel
        libyaml libyaml-devel bzip2 bzip2-devel
        libxml2 libxml2-devel libxslt libxslt-devel
        sqlite sqlite-devel
        ImageMagick ImageMagick-devel
        httpd httpd-devel
        patch curl
        policycoreutils-python   # SELinux用 semanage
    )

    log "基本パッケージを収集中..."
    yum install --downloadonly --downloaddir="$WORK_DIR/rpms" "${BASE_PKGS[@]}" 2>&1 | \
        grep -E 'already installed|downloading|No package' || true

    # MariaDB
    MARIADB_PKGS=(
        MariaDB-server MariaDB-client MariaDB-devel
        MariaDB-common MariaDB-compat
    )
    log "MariaDBパッケージを収集中..."
    yum install --downloadonly --downloaddir="$WORK_DIR/mariadb" \
        --disablerepo='*' --enablerepo='mariadb-build' \
        "${MARIADB_PKGS[@]}" 2>&1 | grep -E 'downloading|No package' || true

    # createrepo (ローカルリポジトリ構築用)
    log "createrepoを収集中..."
    yum install --downloadonly --downloaddir="$WORK_DIR/rpms" createrepo 2>/dev/null || true

    RPM_COUNT=$(find "$WORK_DIR/rpms" "$WORK_DIR/mariadb" -name "*.rpm" 2>/dev/null | wc -l)
    log "収集済みRPM: ${RPM_COUNT}個"
}

# ==============================================================================
# 3. Ruby 2.7.8 ソース収集
# ==============================================================================
collect_ruby() {
    header "Ruby ${RUBY_VERSION} ソース収集"
    RUBY_MINOR="${RUBY_VERSION%.*}"   # "2.7"
    RUBY_URL="https://cache.ruby-lang.org/pub/ruby/${RUBY_MINOR}/ruby-${RUBY_VERSION}.tar.gz"

    log "Rubyソースをダウンロード中..."
    curl -fL --retry 3 -o "$WORK_DIR/ruby/ruby-${RUBY_VERSION}.tar.gz" "$RUBY_URL"
    log "ダウンロード完了: ruby-${RUBY_VERSION}.tar.gz"
}

# ==============================================================================
# 4. Redmine アーカイブ収集
# ==============================================================================
collect_redmine() {
    header "Redmine ${REDMINE_VERSION} 収集"
    REDMINE_URL="https://www.redmine.org/releases/redmine-${REDMINE_VERSION}.tar.gz"

    log "Redmineをダウンロード中..."
    curl -fL --retry 3 -o "$WORK_DIR/redmine/redmine-${REDMINE_VERSION}.tar.gz" "$REDMINE_URL"
    log "ダウンロード完了: redmine-${REDMINE_VERSION}.tar.gz"
}

# ==============================================================================
# 5. Gem 収集 (bundle package)
# ==============================================================================
collect_gems() {
    header "Gem 収集"

    # Rubyが未インストールの場合はRuby 2.7をまずビルド
    if ! ruby -e "exit(RUBY_VERSION >= '2.7.0' ? 0 : 1)" 2>/dev/null; then
        warn "Ruby 2.7以上が見つかりません。Gemの収集をスキップします。"
        warn "別途 Ruby 2.7 環境で以下を実行し gems/ に *.gem を配置してください:"
        warn "  cd redmine-${REDMINE_VERSION}"
        warn "  echo \"gem 'mysql2'\" >> Gemfile"
        warn "  echo \"gem 'passenger'\" >> Gemfile"
        warn "  bundle install && bundle package --no-install --all"
        warn "  cp vendor/cache/*.gem /path/to/gems/"
        return 0
    fi

    # bundlerインストール
    gem install bundler --no-document 2>/dev/null || true

    # Redmineを一時展開してgem収集
    TMP_RM=$(mktemp -d)
    tar xzf "$WORK_DIR/redmine/redmine-${REDMINE_VERSION}.tar.gz" -C "$TMP_RM"
    pushd "$TMP_RM/redmine-${REDMINE_VERSION}"

    # mysql2 と passenger を追加
    grep -q "mysql2"    Gemfile || echo "gem 'mysql2'"    >> Gemfile
    grep -q "passenger" Gemfile || echo "gem 'passenger'" >> Gemfile

    # gem収集
    bundle config set path vendor/bundle
    bundle config set without "development test"
    bundle install 2>&1 | tail -5
    bundle package --no-install --all 2>&1 | tail -3

    cp vendor/cache/*.gem "$WORK_DIR/gems/" 2>/dev/null || true
    popd
    rm -rf "$TMP_RM"

    GEM_COUNT=$(find "$WORK_DIR/gems" -name "*.gem" | wc -l)
    log "収集済みgem: ${GEM_COUNT}個"
}

# ==============================================================================
# 6. 埋め込みインストールスクリプト生成
# ==============================================================================
create_install_script() {
    header "インストールスクリプト生成"
    cp "$(dirname "$0")/installer/install.sh" "$WORK_DIR/installer/install.sh" 2>/dev/null || {
        # install.sh が同ディレクトリにない場合はエラー
        error "installer/install.sh が見つかりません。build_runfile.sh と同じディレクトリに installer/install.sh を配置してください。"
    }
    chmod +x "$WORK_DIR/installer/install.sh"
    log "install.sh をバンドルしました"
}

# ==============================================================================
# 7. .run ファイル生成 (自己展開形式)
# ==============================================================================
build_run_file() {
    header ".run ファイル生成"

    log "アーカイブを圧縮中 (時間がかかります)..."
    ARCHIVE=$(mktemp /tmp/redmine_archive_XXXXXX.tar.gz)
    tar czf "$ARCHIVE" -C "$WORK_DIR" .

    ARCHIVE_SIZE=$(du -sh "$ARCHIVE" | cut -f1)
    log "アーカイブサイズ: $ARCHIVE_SIZE"

    log ".run ファイルを生成中: $OUTPUT_RUN"

    # ヘッダースクリプト (自己展開ロジック) を生成
    cat > "$OUTPUT_RUN" << 'HEADER_EOF'
#!/bin/bash
# ==============================================================================
# Redmine RHEL7 オフラインインストーラー (自己展開形式)
# ==============================================================================
# 使い方: sudo bash redmine_rhel7.run [オプション]
#
# オプション:
#   --extract-only <dir>  インストールせず指定ディレクトリに展開のみ
#   --help                このヘルプを表示
# ==============================================================================
set -euo pipefail

SELF="$0"
EXTRACT_ONLY=false
EXTRACT_DIR=""

# 引数解析
while [[ $# -gt 0 ]]; do
    case "$1" in
        --extract-only) EXTRACT_ONLY=true; EXTRACT_DIR="${2:-/tmp/redmine_extracted}"; shift 2 ;;
        --help|-h)
            grep '^#' "$SELF" | head -15 | sed 's/^# \{0,2\}//'
            exit 0 ;;
        *) echo "不明なオプション: $1"; exit 1 ;;
    esac
done

echo "========================================================"
echo " Redmine RHEL7 オフラインインストーラー"
echo "========================================================"

# アーカイブ開始行を検出
SKIP=$(awk '/^__ARCHIVE_BELOW__$/ { print NR+1; exit }' "$SELF")
if [[ -z "$SKIP" ]]; then
    echo "[ERROR] アーカイブデータが見つかりません。ファイルが破損している可能性があります。"
    exit 1
fi

# 展開先ディレクトリ
if $EXTRACT_ONLY; then
    EXTRACT_TARGET="$EXTRACT_DIR"
    echo "[INFO]  展開先: $EXTRACT_TARGET"
else
    EXTRACT_TARGET=$(mktemp -d /tmp/redmine_installer_XXXXXX)
    echo "[INFO]  一時展開先: $EXTRACT_TARGET"
fi

mkdir -p "$EXTRACT_TARGET"
echo "[INFO]  アーカイブを展開中..."
tail -n +"$SKIP" "$SELF" | tar xzf - -C "$EXTRACT_TARGET"
echo "[INFO]  展開完了"

if $EXTRACT_ONLY; then
    echo "[INFO]  展開のみモードで完了しました。"
    echo "[INFO]  インストールするには: sudo bash $EXTRACT_TARGET/installer/install.sh"
    exit 0
fi

# インストール実行
chmod +x "$EXTRACT_TARGET/installer/install.sh"

# インストール後に一時ディレクトリを自動削除
cleanup() {
    echo "[INFO]  一時ファイルを削除中: $EXTRACT_TARGET"
    rm -rf "$EXTRACT_TARGET"
}
trap cleanup EXIT

exec "$EXTRACT_TARGET/installer/install.sh" \
    --pkg-dir "$EXTRACT_TARGET" \
    "$@"

exit 0
__ARCHIVE_BELOW__
HEADER_EOF

    # アーカイブをヘッダーに追記
    cat "$ARCHIVE" >> "$OUTPUT_RUN"
    rm -f "$ARCHIVE"

    chmod +x "$OUTPUT_RUN"
    FINAL_SIZE=$(du -sh "$OUTPUT_RUN" | cut -f1)
    log "生成完了: $OUTPUT_RUN ($FINAL_SIZE)"
}

# ==============================================================================
# メイン
# ==============================================================================
main() {
    echo -e "\n${BLUE}Redmine ${REDMINE_VERSION} / Ruby ${RUBY_VERSION} インストーラービルド開始${NC}\n"

    [[ $EUID -ne 0 ]] && warn "rootではありません。一部のyumダウンロードが失敗する可能性があります。"

    setup_mariadb_repo
    collect_rpms
    collect_ruby
    collect_redmine
    collect_gems
    create_install_script
    build_run_file

    # MariaDB用一時リポジトリを削除
    rm -f /etc/yum.repos.d/mariadb-build.repo

    echo ""
    echo -e "${GREEN}================================================${NC}"
    echo -e "${GREEN} ビルド完了!${NC}"
    echo -e "${GREEN} 生成ファイル: $OUTPUT_RUN${NC}"
    echo -e "${GREEN}================================================${NC}"
    echo ""
    echo "【オフラインサーバへの転送・実行手順】"
    echo "  1. ファイルを転送:  scp redmine_rhel7.run user@offline-server:/tmp/"
    echo "  2. サーバで実行:    sudo bash /tmp/redmine_rhel7.run"
    echo ""
    echo "【展開のみ (インストールせず中身を確認したい場合)】"
    echo "  sudo bash redmine_rhel7.run --extract-only /tmp/redmine_check"
}

main "$@"
