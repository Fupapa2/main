# オフラインパッケージ配置ガイド

## ディレクトリ構成

```
offline_packages/
├── README.md           ← このファイル
├── rpms/               ← 基本RPMパッケージ
├── ruby/               ← Ruby ソース or RPM
├── gems/               ← Redmine用 Gemファイル一式
├── redmine/            ← Redmine アーカイブ
└── mariadb/            ← MariaDB RPMパッケージ
```

---

## 各ディレクトリに配置するファイル

### `rpms/` — 基本RPMパッケージ
インターネット接続できるRHEL7環境で以下を収集してください。

```bash
# 収集コマンド (インターネット接続環境で実行)
mkdir -p offline_packages/rpms
yum install --downloadonly --downloaddir=offline_packages/rpms \
    gcc gcc-c++ make autoconf automake libtool \
    zlib zlib-devel openssl openssl-devel \
    readline readline-devel libffi libffi-devel \
    libyaml libyaml-devel \
    ImageMagick ImageMagick-devel \
    httpd httpd-devel \
    git patch bzip2 bzip2-devel \
    libxml2 libxml2-devel libxslt libxslt-devel \
    sqlite sqlite-devel
```

---

### `ruby/` — Ruby 3.2.3 ソース
```bash
mkdir -p offline_packages/ruby
# Rubyソースをダウンロード
curl -o offline_packages/ruby/ruby-3.2.3.tar.gz \
    https://cache.ruby-lang.org/pub/ruby/3.2/ruby-3.2.3.tar.gz
```

> RPMが入手できる場合は `ruby-3.2.3-*.x86_64.rpm` を配置してもOK

---

### `mariadb/` — MariaDB 10.x RPMパッケージ
```bash
mkdir -p offline_packages/mariadb

# MariaDB公式リポジトリを設定後にダウンロード
cat > /etc/yum.repos.d/mariadb.repo << 'EOF'
[mariadb]
name = MariaDB
baseurl = https://downloads.mariadb.com/MariaDB/mariadb-10.11/yum/rhel7-amd64
gpgkey = https://downloads.mariadb.com/MariaDB/RPM-GPG-KEY-MariaDB
gpgcheck = 1
EOF

yum install --downloadonly --downloaddir=offline_packages/mariadb \
    MariaDB-server MariaDB-client MariaDB-devel MariaDB-common MariaDB-compat
```

---

### `redmine/` — Redmine アーカイブ
```bash
mkdir -p offline_packages/redmine
curl -o offline_packages/redmine/redmine-5.1.4.tar.gz \
    https://www.redmine.org/releases/redmine-5.1.4.tar.gz
```

---

### `gems/` — Redmine用 Gem一式 (最重要)
インターネット接続できるRHEL7環境のRedmineディレクトリで収集します。

```bash
# 1. Ruby と bundler をインストール済みの環境で実施
# 2. Redmineを展開

tar xzf redmine-5.1.4.tar.gz
cd redmine-5.1.4

# Gemfileにmysql2とpassengerを追加
echo "gem 'mysql2'" >> Gemfile
echo "gem 'passenger'" >> Gemfile

# gemをキャッシュとして収集
bundle config set path vendor/bundle
bundle config set without "development test"
bundle install
bundle package --no-install --all

# vendor/cache の中身をコピー
cp vendor/cache/*.gem /path/to/offline_packages/gems/
```

---

## 使用方法

1. このリポジトリをオフライン環境にコピー
2. `offline_packages/` に上記ファイルを配置
3. 以下を実行:

```bash
sudo bash redmine_offline_install.sh
```

---

## 設定値のカスタマイズ

`redmine_offline_install.sh` の先頭にある設定値を環境に合わせて変更:

| 変数                  | デフォルト値         | 説明                      |
|-----------------------|----------------------|---------------------------|
| `REDMINE_VERSION`     | `5.1.4`              | Redmineバージョン         |
| `RUBY_VERSION`        | `3.2.3`              | Rubyバージョン            |
| `REDMINE_DB_NAME`     | `redmine`            | データベース名            |
| `REDMINE_DB_USER`     | `redmine`            | DBユーザー名              |
| `REDMINE_DB_PASS`     | `RedminePass@2024`   | DBパスワード ★要変更      |
| `REDMINE_INSTALL_DIR` | `/opt/redmine`       | インストール先ディレクトリ|

---

## インストール後の確認

```bash
# サービス状態確認
systemctl status httpd mariadb

# ログ確認
tail -f /var/log/redmine_install.log
tail -f /var/log/httpd/redmine_error.log

# ブラウザでアクセス
http://<サーバーIPアドレス>/
# 初期ログイン: admin / admin
```

---

## トラブルシューティング

### Passengerビルドエラー
```bash
# 開発ツールが不足している場合
yum localinstall offline_packages/rpms/gcc-*.rpm
yum localinstall offline_packages/rpms/make-*.rpm
```

### データベース接続エラー
```bash
# MariaDBログ確認
journalctl -u mariadb -n 50
# 接続テスト
mysql -u redmine -p redmine
```

### SELinuxによるブロック
```bash
# SELinuxエラー確認
ausearch -m avc -ts recent | audit2why
# 一時的に無効化して確認
setenforce 0
```
