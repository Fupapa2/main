#!/bin/bash
# ==============================================================================
# Redmine RHEL7 オフラインインストーラー (組み込みスクリプト)
# ==============================================================================
# このスクリプトは redmine_rhel7.run の内部から呼び出されます。
# 直接実行する場合: sudo bash install.sh --pkg-dir /path/to/extracted
# ==============================================================================
set -euo pipefail

# ---- デフォルト設定 (変更可) ----
REDMINE_VERSION="5.1.4"
RUBY_VERSION="2.7.8"        # RHEL7: OpenSSL 1.0.2 対応のため 2.7 系を使用
REDMINE_DB_NAME="redmine"
REDMINE_DB_USER="redmine"
REDMINE_DB_PASS="RedminePass@$(date +%Y)"   # 初期パスワード (後で変更推奨)
REDMINE_INSTALL_DIR="/opt/redmine"
REDMINE_USER="redmine"
LOG_FILE="/var/log/redmine_install.log"
PKG_DIR=""   # --pkg-dir で上書きされる

# ---- カラー出力 ----
RED='\033[0;31m'; GREEN='\033[0;32m'
YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
log()    { echo -e "${GREEN}[INFO]${NC}  $*" | tee -a "$LOG_FILE"; }
warn()   { echo -e "${YELLOW}[WARN]${NC}  $*" | tee -a "$LOG_FILE"; }
error()  { echo -e "${RED}[ERROR]${NC} $*" | tee -a "$LOG_FILE"; exit 1; }
header() {
    echo -e "\n${BLUE}====================================${NC}" | tee -a "$LOG_FILE"
    echo -e "${BLUE} $*${NC}" | tee -a "$LOG_FILE"
    echo -e "${BLUE}====================================${NC}" | tee -a "$LOG_FILE"
}

# ---- 引数解析 ----
while [[ $# -gt 0 ]]; do
    case "$1" in
        --pkg-dir) PKG_DIR="$2"; shift 2 ;;
        --db-pass)  REDMINE_DB_PASS="$2"; shift 2 ;;
        --install-dir) REDMINE_INSTALL_DIR="$2"; shift 2 ;;
        --help|-h)
            echo "使い方: sudo bash install.sh --pkg-dir <展開ディレクトリ> [オプション]"
            echo "  --db-pass      <パスワード>  DBパスワード (デフォルト: 自動生成)"
            echo "  --install-dir  <パス>        インストール先 (デフォルト: /opt/redmine)"
            exit 0 ;;
        *) warn "不明な引数: $1"; shift ;;
    esac
done

[[ -z "$PKG_DIR" ]] && error "--pkg-dir を指定してください。"
[[ $EUID -ne 0 ]] && error "このスクリプトは root 権限で実行してください。"
[[ -d "$PKG_DIR" ]] || error "PKGディレクトリが存在しません: $PKG_DIR"

# ==============================================================================
# 0. 前提チェック
# ==============================================================================
step_check() {
    header "前提チェック"

    # OS確認
    if grep -q "release 7" /etc/redhat-release 2>/dev/null; then
        log "OS: $(cat /etc/redhat-release) ✓"
    else
        warn "RHEL7 以外の環境: $(cat /etc/redhat-release 2>/dev/null || echo '不明')"
        read -rp "続行しますか? [y/N]: " ans
        [[ "$ans" =~ ^[Yy]$ ]] || error "インストールを中断しました。"
    fi

    # 必須ディレクトリ確認
    for d in rpms ruby gems redmine mariadb installer; do
        [[ -d "$PKG_DIR/$d" ]] || error "必須ディレクトリが不足: $PKG_DIR/$d"
    done

    REDMINE_ARCHIVE=$(find "$PKG_DIR/redmine" -name "redmine-${REDMINE_VERSION}.tar.gz" | head -1)
    [[ -n "$REDMINE_ARCHIVE" ]] || error "Redmineアーカイブが見つかりません"

    RUBY_SRC=$(find "$PKG_DIR/ruby" -name "ruby-${RUBY_VERSION}.tar.gz" | head -1)
    [[ -n "$RUBY_SRC" ]] || error "Rubyソースが見つかりません: ruby-${RUBY_VERSION}.tar.gz"

    log "前提チェック完了"
}

# ==============================================================================
# 1. ローカル YUM リポジトリ設定
# ==============================================================================
step_local_repo() {
    header "ローカル YUM リポジトリ設定"

    # 既存リポジトリをバックアップ
    mkdir -p /etc/yum.repos.d/backup_by_redmine_installer
    find /etc/yum.repos.d/ -maxdepth 1 -name "*.repo" \
        -exec mv {} /etc/yum.repos.d/backup_by_redmine_installer/ \; 2>/dev/null || true

    # createrepo でメタデータ生成 (あれば使う)
    if command -v createrepo &>/dev/null; then
        createrepo --update "$PKG_DIR/rpms"    &>/dev/null || true
        createrepo --update "$PKG_DIR/mariadb" &>/dev/null || true
    fi

    cat > /etc/yum.repos.d/redmine-offline.repo << EOF
[redmine-offline-base]
name=Redmine Offline Base
baseurl=file://${PKG_DIR}/rpms
enabled=1
gpgcheck=0

[redmine-offline-mariadb]
name=Redmine Offline MariaDB
baseurl=file://${PKG_DIR}/mariadb
enabled=1
gpgcheck=0
EOF

    yum clean all &>/dev/null
    log "ローカルリポジトリ設定完了"
}

# ==============================================================================
# 2. 依存パッケージインストール
# ==============================================================================
step_install_deps() {
    header "依存パッケージインストール"

    # まずcreaterepをRPMから直接インストール (メタデータ生成用)
    find "$PKG_DIR/rpms" -name "createrepo-*.rpm" -exec rpm -ivh --nodeps {} \; 2>/dev/null || true
    if command -v createrepo &>/dev/null; then
        createrepo --update "$PKG_DIR/rpms"    &>/dev/null || true
        createrepo --update "$PKG_DIR/mariadb" &>/dev/null || true
        yum clean all &>/dev/null
    fi

    PACKAGES=(
        gcc gcc-c++ make autoconf automake libtool
        zlib zlib-devel openssl openssl-devel
        readline readline-devel libffi libffi-devel
        libyaml libyaml-devel bzip2 bzip2-devel
        libxml2 libxml2-devel libxslt libxslt-devel
        sqlite sqlite-devel
        ImageMagick ImageMagick-devel
        httpd httpd-devel
        patch
        policycoreutils-python
    )

    yum install -y "${PACKAGES[@]}" 2>&1 | tee -a "$LOG_FILE" | grep -E 'Installing|already|Error' || true
    log "依存パッケージインストール完了"
}

# ==============================================================================
# 3. MariaDB インストール・設定
# ==============================================================================
step_mariadb() {
    header "MariaDB インストール・設定"

    # MariaDB RPM インストール
    yum install -y MariaDB-server MariaDB-client MariaDB-devel \
        MariaDB-common MariaDB-compat 2>&1 | tee -a "$LOG_FILE" | grep -E 'Installing|already|Error' || true

    systemctl enable mariadb
    systemctl start mariadb

    log "MariaDB 初期設定中..."
    # MariaDB 10.x のルートパスワード設定と Redmine DB 作成
    ROOT_PASS="MariaRoot@$(date +%Y%m)"
    mysql -u root << SQL 2>/dev/null || mysql -u root -p"$ROOT_PASS" << SQL
SET PASSWORD FOR 'root'@'localhost' = PASSWORD('${ROOT_PASS}');
DELETE FROM mysql.user WHERE User='';
DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost','127.0.0.1','::1');
DROP DATABASE IF EXISTS test;
CREATE DATABASE IF NOT EXISTS ${REDMINE_DB_NAME} CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${REDMINE_DB_USER}'@'localhost' IDENTIFIED BY '${REDMINE_DB_PASS}';
GRANT ALL PRIVILEGES ON ${REDMINE_DB_NAME}.* TO '${REDMINE_DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL

    # rootパスワードをローカルに保存 (管理者用)
    echo "MariaDB root password: ${ROOT_PASS}" > /root/.redmine_db_credentials
    chmod 600 /root/.redmine_db_credentials
    log "MariaDB設定完了 (資格情報: /root/.redmine_db_credentials)"
}

# ==============================================================================
# 4. Ruby 2.7.8 ビルド (ソースから)
# ==============================================================================
step_ruby() {
    header "Ruby ${RUBY_VERSION} インストール (ソースビルド)"

    # 既存確認
    if ruby -e "exit(RUBY_VERSION >= '2.7.0' ? 0 : 1)" 2>/dev/null; then
        log "互換Ruby発見: $(ruby -v) - スキップします"
        return 0
    fi

    TMP_RUBY=$(mktemp -d)
    log "Rubyをビルド中 (10〜20分かかる場合があります)..."
    tar xzf "$RUBY_SRC" -C "$TMP_RUBY"
    pushd "$TMP_RUBY/ruby-${RUBY_VERSION}"

    ./configure \
        --prefix=/usr/local \
        --enable-shared \
        --disable-install-doc \
        --with-openssl-dir=/usr \
        2>&1 | tail -3 | tee -a "$LOG_FILE"

    make -j"$(nproc)" 2>&1 | tail -5 | tee -a "$LOG_FILE"
    make install 2>&1 | tail -3 | tee -a "$LOG_FILE"

    popd
    rm -rf "$TMP_RUBY"

    # 動的リンクライブラリ更新
    echo "/usr/local/lib" > /etc/ld.so.conf.d/ruby-local.conf
    ldconfig

    log "Ruby インストール完了: $(ruby -v)"

    # gemのドキュメント生成無効化 (オフライン環境での速度向上)
    cat > /etc/gemrc << 'EOF'
install: --no-document
update:  --no-document
EOF
}

# ==============================================================================
# 5. Bundler インストール
# ==============================================================================
step_bundler() {
    header "Bundler インストール"

    BUNDLER_GEM=$(find "$PKG_DIR/gems" -name "bundler-*.gem" 2>/dev/null | sort -V | tail -1)
    if [[ -n "$BUNDLER_GEM" ]]; then
        gem install --local "$BUNDLER_GEM" 2>&1 | tee -a "$LOG_FILE"
    else
        gem install bundler --no-document 2>&1 | tee -a "$LOG_FILE" || \
            error "Bundlerのインストール失敗。gems/ に bundler-*.gem を配置してください。"
    fi

    log "Bundler完了: $(bundle -v)"
}

# ==============================================================================
# 6. Redmine 展開・設定
# ==============================================================================
step_redmine() {
    header "Redmine ${REDMINE_VERSION} セットアップ"

    mkdir -p "$REDMINE_INSTALL_DIR"
    tar xzf "$REDMINE_ARCHIVE" -C /tmp/
    cp -r "/tmp/redmine-${REDMINE_VERSION}/." "$REDMINE_INSTALL_DIR/"
    rm -rf "/tmp/redmine-${REDMINE_VERSION}"

    # database.yml
    cat > "${REDMINE_INSTALL_DIR}/config/database.yml" << EOF
production:
  adapter: mysql2
  database: ${REDMINE_DB_NAME}
  host: localhost
  username: ${REDMINE_DB_USER}
  password: "${REDMINE_DB_PASS}"
  encoding: utf8mb4
  pool: 5
EOF
    chmod 600 "${REDMINE_INSTALL_DIR}/config/database.yml"

    # configuration.yml (メール設定は後で管理画面から設定)
    [[ -f "${REDMINE_INSTALL_DIR}/config/configuration.yml" ]] || \
    cat > "${REDMINE_INSTALL_DIR}/config/configuration.yml" << 'EOF'
default:
  # メール送信設定 (管理画面 > メール通知 から設定可能)
  # email_delivery:
  #   delivery_method: :smtp
  #   smtp_settings:
  #     address: "mail.example.com"
  #     port: 25
EOF
    chmod 600 "${REDMINE_INSTALL_DIR}/config/configuration.yml"

    log "Redmine展開完了"
}

# ==============================================================================
# 7. Gem インストール (オフライン)
# ==============================================================================
step_gems() {
    header "Gem インストール (オフライン)"

    cd "$REDMINE_INSTALL_DIR"

    grep -q "mysql2"    Gemfile || echo "gem 'mysql2'"    >> Gemfile
    grep -q "passenger" Gemfile || echo "gem 'passenger'" >> Gemfile

    # gemキャッシュをコピー
    mkdir -p "${REDMINE_INSTALL_DIR}/vendor/cache"
    cp "$PKG_DIR/gems/"*.gem "${REDMINE_INSTALL_DIR}/vendor/cache/" 2>/dev/null || \
        warn "gemsディレクトリにgemファイルがありません"

    bundle config set --local path "${REDMINE_INSTALL_DIR}/vendor/bundle"
    bundle config set --local without "development test"
    bundle install --local 2>&1 | tee -a "$LOG_FILE" || \
        error "bundle install 失敗。必要なgemがすべて gems/ に含まれているか確認してください。"

    log "Gem インストール完了"
}

# ==============================================================================
# 8. Redmine 初期化
# ==============================================================================
step_init_redmine() {
    header "Redmine 初期化"
    cd "$REDMINE_INSTALL_DIR"

    log "シークレットキー生成中..."
    bundle exec rake generate_secret_token RAILS_ENV=production 2>&1 | tee -a "$LOG_FILE"

    log "DBマイグレーション中..."
    bundle exec rake db:migrate RAILS_ENV=production 2>&1 | tee -a "$LOG_FILE"

    log "デフォルトデータ投入中 (日本語)..."
    REDMINE_LANG=ja bundle exec rake redmine:load_default_data RAILS_ENV=production 2>&1 | tee -a "$LOG_FILE"

    log "Redmine初期化完了"
}

# ==============================================================================
# 9. Passenger + Apache 設定
# ==============================================================================
step_passenger() {
    header "Passenger + Apache 設定"

    cd "$REDMINE_INSTALL_DIR"

    log "Passenger Apache モジュールをビルド中..."
    bundle exec passenger-install-apache2-module --auto --languages ruby \
        2>&1 | tee -a "$LOG_FILE"

    PASSENGER_ROOT=$(bundle exec passenger-config --root)
    PASSENGER_SO=$(bundle exec passenger-config --apache2-module-path)
    RUBY_BIN=$(which ruby)

    cat > /etc/httpd/conf.d/redmine.conf << EOF
# ---- Passenger 設定 ----
LoadModule passenger_module ${PASSENGER_SO}
<IfModule mod_passenger.c>
    PassengerRoot ${PASSENGER_ROOT}
    PassengerDefaultRuby ${RUBY_BIN}
    PassengerMaxPoolSize 5
    PassengerMinInstances 1
    PassengerMaxRequests 1000
    PassengerStatThrottleRate 10
</IfModule>

# ---- Redmine VirtualHost ----
<VirtualHost *:80>
    ServerName $(hostname -f 2>/dev/null || hostname)
    DocumentRoot ${REDMINE_INSTALL_DIR}/public

    <Directory "${REDMINE_INSTALL_DIR}/public">
        Options FollowSymLinks
        AllowOverride None
        Require all granted
    </Directory>

    ErrorLog  /var/log/httpd/redmine_error.log
    CustomLog /var/log/httpd/redmine_access.log combined
</VirtualHost>
EOF

    log "Apache + Passenger設定完了"
}

# ==============================================================================
# 10. パーミッション設定
# ==============================================================================
step_permissions() {
    header "パーミッション設定"

    id "$REDMINE_USER" &>/dev/null || \
        useradd -r -d "$REDMINE_INSTALL_DIR" -s /sbin/nologin "$REDMINE_USER"

    chown -R "${REDMINE_USER}:${REDMINE_USER}" "$REDMINE_INSTALL_DIR"

    for dir in files log tmp tmp/pdf public/plugin_assets; do
        mkdir -p "${REDMINE_INSTALL_DIR}/${dir}"
        chmod 755 "${REDMINE_INSTALL_DIR}/${dir}"
        chown -R "${REDMINE_USER}:${REDMINE_USER}" "${REDMINE_INSTALL_DIR}/${dir}"
    done

    # Apacheがアクセスできるようにグループ追加
    usermod -aG "$REDMINE_USER" apache 2>/dev/null || true
    chmod g+rx "$REDMINE_INSTALL_DIR"

    log "パーミッション設定完了"
}

# ==============================================================================
# 11. SELinux / Firewall
# ==============================================================================
step_selinux_fw() {
    header "SELinux / Firewall 設定"

    if command -v getenforce &>/dev/null && [[ "$(getenforce)" != "Disabled" ]]; then
        semanage fcontext -a -t httpd_sys_content_t    "${REDMINE_INSTALL_DIR}(/.*)?"         2>/dev/null || true
        semanage fcontext -a -t httpd_sys_rw_content_t "${REDMINE_INSTALL_DIR}/files(/.*)?"   2>/dev/null || true
        semanage fcontext -a -t httpd_sys_rw_content_t "${REDMINE_INSTALL_DIR}/log(/.*)?"     2>/dev/null || true
        semanage fcontext -a -t httpd_sys_rw_content_t "${REDMINE_INSTALL_DIR}/tmp(/.*)?"     2>/dev/null || true
        restorecon -Rv "$REDMINE_INSTALL_DIR" 2>/dev/null || true
        setsebool -P httpd_can_network_connect_db 1 2>/dev/null || true
        log "SELinux コンテキスト設定完了"
    else
        log "SELinux 無効またはPermissive - スキップ"
    fi

    if systemctl is-active --quiet firewalld; then
        firewall-cmd --permanent --add-service=http
        firewall-cmd --reload
        log "Firewall HTTP(80) 開放完了"
    else
        log "firewalld 停止中 - スキップ"
    fi
}

# ==============================================================================
# 12. サービス起動
# ==============================================================================
step_start_services() {
    header "サービス起動"
    systemctl enable httpd mariadb
    systemctl restart mariadb
    systemctl restart httpd
    log "httpd / mariadb 起動完了"
}

# ==============================================================================
# 13. 動作確認
# ==============================================================================
step_verify() {
    header "動作確認"
    sleep 5

    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost/" 2>/dev/null || echo "000")
    if [[ "$HTTP_CODE" == "200" ]]; then
        log "HTTP応答: 200 OK ✓"
    else
        warn "HTTP応答: $HTTP_CODE (起動に時間がかかる場合があります)"
    fi

    cd "$REDMINE_INSTALL_DIR"
    if bundle exec rake db:migrate:status RAILS_ENV=production &>/dev/null; then
        log "DB接続: OK ✓"
    else
        warn "DB接続を確認してください"
    fi
}

# ==============================================================================
# メイン
# ==============================================================================
main() {
    mkdir -p "$(dirname "$LOG_FILE")"
    echo "Redmine インストール開始: $(date)" > "$LOG_FILE"

    echo -e "${BLUE}"
    echo "========================================================"
    echo " Redmine ${REDMINE_VERSION} オフラインインストーラー"
    echo " 対象: RHEL 7.x  /  Ruby ${RUBY_VERSION}"
    echo "========================================================"
    echo -e "${NC}"

    step_check
    step_local_repo
    step_install_deps
    step_mariadb
    step_ruby
    step_bundler
    step_redmine
    step_gems
    step_init_redmine
    step_passenger
    step_permissions
    step_selinux_fw
    step_start_services
    step_verify

    SERVER_IP=$(hostname -I | awk '{print $1}')

    echo -e "${GREEN}"
    echo "========================================================"
    echo " インストール完了!"
    echo "========================================================"
    echo " アクセスURL  : http://${SERVER_IP}/"
    echo " 初期ログイン : admin / admin"
    echo " DBパスワード : /root/.redmine_db_credentials 参照"
    echo " インストールログ: ${LOG_FILE}"
    echo "--------------------------------------------------------"
    echo " !! 初回ログイン後すぐに管理者パスワードを変更してください !!"
    echo "========================================================"
    echo -e "${NC}"
}

main "$@"
