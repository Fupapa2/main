#!/bin/bash
# ==============================================================================
# Redmine オフラインインストールスクリプト for RHEL7
# ==============================================================================
# 動作環境: Red Hat Enterprise Linux 7.x (オフライン環境)
# Redmine バージョン: 5.1.x
# Ruby バージョン: 3.2.x (オフラインRPMから導入)
# データベース: MariaDB 10.x
# Webサーバー: Apache httpd + Phusion Passenger
#
# 【事前準備】
#   以下のディレクトリ構成でファイルを配置してください:
#     offline_packages/
#       rpms/         ... 必要なRPMパッケージ一式
#       ruby/         ... Ruby ソースまたは RPM
#       gems/         ... Redmine用 gem キャッシュ
#       redmine/      ... Redmine ソースアーカイブ (redmine-5.1.x.tar.gz)
#       mariadb/      ... MariaDB RPMパッケージ
# ==============================================================================

set -euo pipefail

# ---- 設定値 (環境に合わせて変更) ----
REDMINE_VERSION="5.1.4"
RUBY_VERSION="3.2.3"
REDMINE_DB_NAME="redmine"
REDMINE_DB_USER="redmine"
REDMINE_DB_PASS="RedminePass@2024"
REDMINE_INSTALL_DIR="/opt/redmine"
REDMINE_USER="redmine"
OFFLINE_PKG_DIR="$(cd "$(dirname "$0")/offline_packages" && pwd)"
LOG_FILE="/var/log/redmine_install.log"

# ---- カラー出力 ----
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log()    { echo -e "${GREEN}[INFO]${NC}  $*" | tee -a "$LOG_FILE"; }
warn()   { echo -e "${YELLOW}[WARN]${NC}  $*" | tee -a "$LOG_FILE"; }
error()  { echo -e "${RED}[ERROR]${NC} $*" | tee -a "$LOG_FILE"; exit 1; }
header() { echo -e "\n${BLUE}==============================${NC}" | tee -a "$LOG_FILE"
           echo -e "${BLUE} $*${NC}" | tee -a "$LOG_FILE"
           echo -e "${BLUE}==============================${NC}" | tee -a "$LOG_FILE"; }

# ==============================================================================
# 0. 前提チェック
# ==============================================================================
check_prerequisites() {
    header "前提チェック"

    # root権限確認
    [[ $EUID -ne 0 ]] && error "このスクリプトは root 権限で実行してください。"

    # RHEL7確認
    if ! grep -q "release 7" /etc/redhat-release 2>/dev/null; then
        warn "RHEL 7 以外の環境が検出されました。続行しますか? [y/N]"
        read -r ans; [[ "$ans" =~ ^[Yy]$ ]] || error "インストールを中断しました。"
    fi
    log "OS: $(cat /etc/redhat-release)"

    # オフラインパッケージディレクトリ確認
    [[ -d "$OFFLINE_PKG_DIR" ]] || error "オフラインパッケージディレクトリが見つかりません: $OFFLINE_PKG_DIR"

    # 必要ディレクトリ確認
    for d in rpms ruby gems redmine mariadb; do
        [[ -d "$OFFLINE_PKG_DIR/$d" ]] || error "ディレクトリが不足しています: $OFFLINE_PKG_DIR/$d"
    done

    # Redmineアーカイブ確認
    REDMINE_ARCHIVE=$(find "$OFFLINE_PKG_DIR/redmine" -name "redmine-${REDMINE_VERSION}.tar.gz" 2>/dev/null | head -1)
    [[ -n "$REDMINE_ARCHIVE" ]] || error "Redmineアーカイブが見つかりません: redmine-${REDMINE_VERSION}.tar.gz"

    log "前提チェック完了"
}

# ==============================================================================
# 1. ローカルYUMリポジトリ設定
# ==============================================================================
setup_local_repo() {
    header "ローカルYUMリポジトリ設定"

    # 既存リポジトリを一時退避
    mkdir -p /etc/yum.repos.d/backup
    find /etc/yum.repos.d/ -maxdepth 1 -name "*.repo" -exec mv {} /etc/yum.repos.d/backup/ \;

    # ローカルリポジトリ設定
    cat > /etc/yum.repos.d/local-offline.repo << EOF
[local-base]
name=Local Offline Base Repository
baseurl=file://${OFFLINE_PKG_DIR}/rpms
enabled=1
gpgcheck=0

[local-mariadb]
name=Local Offline MariaDB Repository
baseurl=file://${OFFLINE_PKG_DIR}/mariadb
enabled=1
gpgcheck=0
EOF

    # createrepoが存在する場合はメタデータ生成
    if command -v createrepo &>/dev/null; then
        createrepo --update "$OFFLINE_PKG_DIR/rpms"   2>/dev/null || true
        createrepo --update "$OFFLINE_PKG_DIR/mariadb" 2>/dev/null || true
    fi

    yum clean all
    log "ローカルYUMリポジトリ設定完了"
}

# ==============================================================================
# 2. 依存パッケージインストール
# ==============================================================================
install_dependencies() {
    header "依存パッケージインストール"

    PACKAGES=(
        gcc gcc-c++ make autoconf automake libtool
        zlib zlib-devel openssl openssl-devel
        readline readline-devel libffi libffi-devel
        libyaml libyaml-devel
        ImageMagick ImageMagick-devel
        mariadb mariadb-server mariadb-devel
        httpd httpd-devel
        git curl wget
        patch
        bzip2 bzip2-devel
        libxml2 libxml2-devel
        libxslt libxslt-devel
        sqlite sqlite-devel
        epel-release
    )

    log "パッケージをインストール中..."
    yum install -y "${PACKAGES[@]}" 2>&1 | tee -a "$LOG_FILE" || \
        warn "一部パッケージのインストールに失敗しました。続行します。"

    log "依存パッケージインストール完了"
}

# ==============================================================================
# 3. Ruby インストール (ソースビルドまたはRPM)
# ==============================================================================
install_ruby() {
    header "Ruby ${RUBY_VERSION} インストール"

    # 既存Rubyバージョン確認
    if command -v ruby &>/dev/null; then
        EXISTING_RUBY=$(ruby -e 'puts RUBY_VERSION')
        log "既存Ruby: $EXISTING_RUBY"
        # バージョンが要件を満たす場合はスキップ
        if ruby -e "exit(RUBY_VERSION >= '3.1.0' ? 0 : 1)" 2>/dev/null; then
            log "Ruby $EXISTING_RUBY は要件を満たしています。スキップします。"
            return 0
        fi
    fi

    # RPMが存在する場合はRPMインストール優先
    RUBY_RPM=$(find "$OFFLINE_PKG_DIR/ruby" -name "ruby-${RUBY_VERSION}*.rpm" 2>/dev/null | head -1)
    if [[ -n "$RUBY_RPM" ]]; then
        log "RPMからRubyをインストール: $RUBY_RPM"
        yum localinstall -y "$OFFLINE_PKG_DIR/ruby"/*.rpm 2>&1 | tee -a "$LOG_FILE"
    else
        # ソースからビルド
        RUBY_SRC=$(find "$OFFLINE_PKG_DIR/ruby" -name "ruby-${RUBY_VERSION}.tar.gz" 2>/dev/null | head -1)
        [[ -n "$RUBY_SRC" ]] || error "Rubyソースが見つかりません: ruby-${RUBY_VERSION}.tar.gz"

        log "ソースからRubyをビルド: $RUBY_SRC"
        TMP_RUBY=$(mktemp -d)
        tar xzf "$RUBY_SRC" -C "$TMP_RUBY"
        pushd "$TMP_RUBY/ruby-${RUBY_VERSION}"
        ./configure \
            --prefix=/usr/local \
            --enable-shared \
            --disable-install-doc \
            --with-openssl-dir=/usr
        make -j"$(nproc)"
        make install
        popd
        rm -rf "$TMP_RUBY"
    fi

    # gem設定 (ドキュメント生成無効化でオフライン高速化)
    cat > /etc/gemrc << 'EOF'
install: --no-document
update:  --no-document
EOF

    log "Ruby インストール完了: $(ruby -v)"
}

# ==============================================================================
# 4. Bundler インストール
# ==============================================================================
install_bundler() {
    header "Bundler インストール"

    BUNDLER_GEM=$(find "$OFFLINE_PKG_DIR/gems" -name "bundler-*.gem" 2>/dev/null | sort -V | tail -1)
    if [[ -n "$BUNDLER_GEM" ]]; then
        gem install --local "$BUNDLER_GEM" 2>&1 | tee -a "$LOG_FILE"
    else
        gem install bundler 2>&1 | tee -a "$LOG_FILE" || \
            error "Bundlerのインストールに失敗しました。offline_packages/gems/ にbundler-*.gemを配置してください。"
    fi

    log "Bundler インストール完了: $(bundle -v)"
}

# ==============================================================================
# 5. MariaDB セットアップ
# ==============================================================================
setup_mariadb() {
    header "MariaDB セットアップ"

    # サービス起動
    systemctl enable mariadb
    systemctl start mariadb

    # mysql_secure_installation 相当の設定
    log "MariaDB 初期設定中..."
    mysql -u root << EOF
-- rootパスワード設定
ALTER USER 'root'@'localhost' IDENTIFIED BY 'RootPass@2024';
-- 匿名ユーザー削除
DELETE FROM mysql.user WHERE User='';
-- リモートrootログイン無効化
DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1');
-- testデータベース削除
DROP DATABASE IF EXISTS test;
DELETE FROM mysql.db WHERE Db='test' OR Db='test\\_%';

-- Redmineデータベース作成
CREATE DATABASE IF NOT EXISTS ${REDMINE_DB_NAME} CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${REDMINE_DB_USER}'@'localhost' IDENTIFIED BY '${REDMINE_DB_PASS}';
GRANT ALL PRIVILEGES ON ${REDMINE_DB_NAME}.* TO '${REDMINE_DB_USER}'@'localhost';
FLUSH PRIVILEGES;
EOF

    log "MariaDB セットアップ完了"
}

# ==============================================================================
# 6. Redmine インストール
# ==============================================================================
install_redmine() {
    header "Redmine ${REDMINE_VERSION} インストール"

    # インストール先準備
    mkdir -p "$REDMINE_INSTALL_DIR"

    # ソース展開
    log "Redmineソースを展開中..."
    tar xzf "$REDMINE_ARCHIVE" -C /tmp/
    cp -r /tmp/redmine-${REDMINE_VERSION}/. "$REDMINE_INSTALL_DIR/"
    rm -rf /tmp/redmine-${REDMINE_VERSION}

    # データベース設定ファイル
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

    # メール設定 (オフライン環境: SMTPをコメントアウト)
    if [[ ! -f "${REDMINE_INSTALL_DIR}/config/configuration.yml" ]]; then
        cat > "${REDMINE_INSTALL_DIR}/config/configuration.yml" << 'EOF'
default:
  # email_delivery:
  #   delivery_method: :smtp
  #   smtp_settings:
  #     address: "smtp.example.com"
  #     port: 25
  #     domain: "example.com"
  attachments_storage_path:
  autologin_cookie_name:
  autologin_cookie_path:
  autologin_cookie_secure:
  scm_subversion_command:
  scm_mercurial_command:
  scm_git_command:
  scm_cvs_command:
  scm_bazaar_command:
  scm_darcs_command:
EOF
    fi

    log "Redmineソース展開完了"
}

# ==============================================================================
# 7. Gem インストール (オフライン)
# ==============================================================================
install_gems() {
    header "Gem インストール (オフライン)"

    cd "$REDMINE_INSTALL_DIR"

    # Gemfileにmysql2を追加 (既存なら確認)
    if ! grep -q "mysql2" Gemfile; then
        echo "gem 'mysql2'" >> Gemfile
    fi

    # Passengerを追加
    if ! grep -q "passenger" Gemfile; then
        echo "gem 'passenger'" >> Gemfile
    fi

    # オフラインインストール
    log "bundle install --local を実行中..."
    bundle config set --local path "${REDMINE_INSTALL_DIR}/vendor/bundle"
    bundle config set --local without "development test"

    # ローカルgemキャッシュをコピー
    mkdir -p "${REDMINE_INSTALL_DIR}/vendor/cache"
    cp -v "$OFFLINE_PKG_DIR/gems/"*.gem "${REDMINE_INSTALL_DIR}/vendor/cache/" 2>/dev/null || true

    # まずローカルから試みる
    if ! bundle install --local 2>&1 | tee -a "$LOG_FILE"; then
        error "bundle install に失敗しました。offline_packages/gems/ に必要なgemが揃っているか確認してください。"
    fi

    log "Gem インストール完了"
}

# ==============================================================================
# 8. Redmine 初期設定
# ==============================================================================
configure_redmine() {
    header "Redmine 初期設定"

    cd "$REDMINE_INSTALL_DIR"

    # セッションシークレット生成
    log "セッションシークレット生成中..."
    bundle exec rake generate_secret_token RAILS_ENV=production 2>&1 | tee -a "$LOG_FILE"

    # データベースマイグレーション
    log "データベースマイグレーション実行中..."
    bundle exec rake db:migrate RAILS_ENV=production 2>&1 | tee -a "$LOG_FILE"

    # デフォルトデータ投入 (日本語)
    log "デフォルトデータ投入中 (日本語)..."
    REDMINE_LANG=ja bundle exec rake redmine:load_default_data RAILS_ENV=production 2>&1 | tee -a "$LOG_FILE"

    log "Redmine 初期設定完了"
}

# ==============================================================================
# 9. Passenger インストール・設定
# ==============================================================================
setup_passenger() {
    header "Phusion Passenger セットアップ"

    # Passenger Apache モジュールのビルド
    log "Passenger Apache モジュールをビルド中..."
    PASSENGER_NATIVE_SUPPORT_OUTPUT_DIR="${REDMINE_INSTALL_DIR}/vendor/bundle" \
        bundle exec passenger-install-apache2-module --auto --languages ruby \
        2>&1 | tee -a "$LOG_FILE"

    # Passengerのインストールパスを取得
    PASSENGER_ROOT=$(bundle exec passenger-config --root 2>/dev/null)
    PASSENGER_SO=$(bundle exec passenger-config --apache2-module-path 2>/dev/null)
    RUBY_PATH=$(which ruby)

    # Apache Passenger設定
    cat > /etc/httpd/conf.d/redmine.conf << EOF
# Passenger モジュール読み込み
LoadModule passenger_module ${PASSENGER_SO}
<IfModule mod_passenger.c>
    PassengerRoot ${PASSENGER_ROOT}
    PassengerDefaultRuby ${RUBY_PATH}
    PassengerMaxPoolSize 5
    PassengerMinInstances 1
</IfModule>

# Redmine VirtualHost設定
<VirtualHost *:80>
    ServerName redmine.example.com
    DocumentRoot ${REDMINE_INSTALL_DIR}/public

    <Directory "${REDMINE_INSTALL_DIR}/public">
        Options FollowSymLinks
        AllowOverride None
        Require all granted
    </Directory>

    # アクセスログ設定
    ErrorLog  /var/log/httpd/redmine_error.log
    CustomLog /var/log/httpd/redmine_access.log combined
</VirtualHost>
EOF

    log "Passenger Apache設定完了"
}

# ==============================================================================
# 10. ファイルパーミッション設定
# ==============================================================================
setup_permissions() {
    header "ファイルパーミッション設定"

    # Redmine専用ユーザー作成
    if ! id "$REDMINE_USER" &>/dev/null; then
        useradd -r -d "$REDMINE_INSTALL_DIR" -s /sbin/nologin "$REDMINE_USER"
        log "ユーザー作成: $REDMINE_USER"
    fi

    # ディレクトリ所有権変更
    chown -R "${REDMINE_USER}:${REDMINE_USER}" "$REDMINE_INSTALL_DIR"

    # 書き込みが必要なディレクトリ
    for dir in files log tmp tmp/pdf public/plugin_assets; do
        mkdir -p "${REDMINE_INSTALL_DIR}/${dir}"
        chmod -R 755 "${REDMINE_INSTALL_DIR}/${dir}"
    done

    # 設定ファイルのパーミッション
    chmod 600 "${REDMINE_INSTALL_DIR}/config/database.yml"
    chmod 600 "${REDMINE_INSTALL_DIR}/config/configuration.yml"

    # Apacheからアクセス可能にする
    usermod -aG "$REDMINE_USER" apache 2>/dev/null || true
    chmod g+rx "$REDMINE_INSTALL_DIR"

    log "パーミッション設定完了"
}

# ==============================================================================
# 11. SELinux / Firewall 設定
# ==============================================================================
setup_selinux_firewall() {
    header "SELinux / Firewall 設定"

    # SELinux設定
    if command -v getenforce &>/dev/null && [[ "$(getenforce)" != "Disabled" ]]; then
        log "SELinux コンテキスト設定中..."
        semanage fcontext -a -t httpd_sys_content_t "${REDMINE_INSTALL_DIR}(/.*)?" 2>/dev/null || true
        semanage fcontext -a -t httpd_sys_rw_content_t "${REDMINE_INSTALL_DIR}/files(/.*)?" 2>/dev/null || true
        semanage fcontext -a -t httpd_sys_rw_content_t "${REDMINE_INSTALL_DIR}/log(/.*)?" 2>/dev/null || true
        semanage fcontext -a -t httpd_sys_rw_content_t "${REDMINE_INSTALL_DIR}/tmp(/.*)?" 2>/dev/null || true
        restorecon -Rv "$REDMINE_INSTALL_DIR" 2>/dev/null || true

        # HTTPDBコネクション許可
        setsebool -P httpd_can_network_connect_db 1 2>/dev/null || true
        setsebool -P httpd_can_network_connect 1 2>/dev/null || true
        log "SELinux 設定完了"
    else
        log "SELinux は無効またはPermissiveです。スキップします。"
    fi

    # Firewall設定
    if systemctl is-active --quiet firewalld; then
        log "Firewall HTTP(80)ポートを開放中..."
        firewall-cmd --permanent --add-service=http
        firewall-cmd --reload
        log "Firewall 設定完了"
    else
        log "firewalld は停止中です。スキップします。"
    fi
}

# ==============================================================================
# 12. Apache 起動・有効化
# ==============================================================================
start_services() {
    header "サービス起動"

    systemctl enable httpd mariadb
    systemctl restart mariadb
    systemctl restart httpd

    log "サービス起動完了"
    systemctl status httpd --no-pager | tee -a "$LOG_FILE" || true
}

# ==============================================================================
# 13. インストール確認
# ==============================================================================
verify_installation() {
    header "インストール確認"

    # Redmine起動テスト
    log "Redmine 動作確認中..."
    sleep 5
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost/" 2>/dev/null || echo "000")

    if [[ "$HTTP_CODE" == "200" ]]; then
        log "✓ Redmine が正常に起動しています (HTTP 200)"
    else
        warn "Redmine の応答コード: $HTTP_CODE  (/var/log/httpd/redmine_error.log を確認してください)"
    fi

    # データベース接続確認
    cd "$REDMINE_INSTALL_DIR"
    if bundle exec rake db:migrate:status RAILS_ENV=production &>/dev/null; then
        log "✓ データベース接続 OK"
    else
        warn "データベース接続に問題があります。設定を確認してください。"
    fi
}

# ==============================================================================
# メイン処理
# ==============================================================================
main() {
    # ログファイル初期化
    mkdir -p "$(dirname "$LOG_FILE")"
    echo "Redmine オフラインインストール開始: $(date)" > "$LOG_FILE"

    echo -e "${BLUE}"
    echo "======================================================"
    echo " Redmine ${REDMINE_VERSION} オフラインインストーラー"
    echo " 対象: RHEL 7.x"
    echo "======================================================"
    echo -e "${NC}"

    check_prerequisites
    setup_local_repo
    install_dependencies
    install_ruby
    install_bundler
    setup_mariadb
    install_redmine
    install_gems
    configure_redmine
    setup_passenger
    setup_permissions
    setup_selinux_firewall
    start_services
    verify_installation

    header "インストール完了"
    echo -e "${GREEN}"
    echo "======================================================"
    echo " Redmine インストールが完了しました！"
    echo "======================================================"
    echo " URL       : http://$(hostname -I | awk '{print $1}')/"
    echo " 管理者    : admin / admin  (初回ログイン後に変更)"
    echo " ログファイル: ${LOG_FILE}"
    echo "------------------------------------------------------"
    echo " !! 重要: 初回ログイン後すぐに管理者パスワードを変更してください !!"
    echo "======================================================"
    echo -e "${NC}"
}

main "$@"
