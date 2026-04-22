#!/bin/bash

# ── COLORS ───────────────────────────
GREEN="\033[0;32m"
RED="\033[0;31m"
BLUE="\033[0;34m"
NC="\033[0m"

log() { echo -e "${BLUE}▶ $1${NC}"; }
success() { echo -e "${GREEN}✔ $1${NC}"; }
error() { echo -e "${RED}✘ $1${NC}"; }

run() {
  CMD="$1"
  DESC="$2"

  log "$DESC"
  eval "$CMD"

  if [ $? -ne 0 ]; then
    error "Failed: $DESC"
    exit 1
  else
    success "$DESC"
  fi
}

# ── INPUT ────────────────────────────
read -p "Enter project name: " PROJECT_NAME
read -p "Enter location (default: current dir): " LOCATION

[ -z "$LOCATION" ] && LOCATION=$(pwd)
LOCATION=${LOCATION/#\~/$HOME}
PROJECT_PATH="$LOCATION/$PROJECT_NAME"

echo ""
echo "[1] Full Stack"
echo "[2] Client only"
echo "[3] Server only"
echo "[4] Admin only"
echo ""

read -p "Choice: " CHOICE

echo ""
echo "Select Database:"
echo "[1] MongoDB"
echo "[2] PostgreSQL"
echo "[3] MySQL"
echo "[4] None"
echo ""

read -p "DB Choice: " DB_CHOICE

[ -d "$PROJECT_PATH" ] && error "Folder exists" && exit 1

# ── ROOT ─────────────────────────────
create_root_files() {
  echo "# $PROJECT_NAME" > "$PROJECT_PATH/README.md"
  echo -e "node_modules/\n.env\ndist/" > "$PROJECT_PATH/.gitignore"
}

# ── CLIENT ───────────────────────────
create_client() {
  mkdir -p "$PROJECT_PATH/client"
  cd "$PROJECT_PATH/client" || exit

  run "npm create vite@latest . -- --template react -- --no-install" "Client scaffold"
  run "npm install react-router-dom" "Client deps"

  mkdir -p src/{components,pages,hooks,utils,assets}

  cd - > /dev/null
}

# ── ADMIN (CLONE) ────────────────────
create_admin() {
  cp -r "$PROJECT_PATH/client" "$PROJECT_PATH/admin"
}

# ── SERVER STRUCTURE ─────────────────
create_server() {
  mkdir -p "$PROJECT_PATH/server"
  mkdir -p "$PROJECT_PATH/server"/{config,controllers,routes,models,middleware,utils}
}

# ── SERVER FILES + DB ────────────────
create_server_files() {
  cd "$PROJECT_PATH/server" || exit

  run "npm init -y" "Init npm"
  run "npm install express cors dotenv" "Base deps"
  run "npm install -D nodemon" "Dev deps"

  case $DB_CHOICE in
    1)
      run "npm install mongoose" "MongoDB"
      DB_IMPORT="const connectDB = require('./config/db'); connectDB();"
      cat <<'EOF' > config/db.js
const mongoose = require('mongoose');

const connectDB = async () => {
  try {
    await mongoose.connect(process.env.MONGO_URI);
    console.log("MongoDB Connected");
  } catch (err) {
    console.error(err);
    process.exit(1);
  }
};

module.exports = connectDB;
EOF
      ENV_DB="MONGO_URI=mongodb://localhost:27017/mydb"
      ;;
    2)
      run "npm install pg" "Postgres"
      DB_IMPORT="require('./config/db')();"
      cat <<'EOF' > config/db.js
const { Pool } = require('pg');

const pool = new Pool({ connectionString: process.env.PG_URI });

module.exports = async () => {
  await pool.connect();
  console.log("Postgres Connected");
};
EOF
      ENV_DB="PG_URI=postgresql://postgres:password@localhost:5432/mydb"
      ;;
    3)
      run "npm install mysql2" "MySQL"
      DB_IMPORT="require('./config/db')();"
      cat <<'EOF' > config/db.js
const mysql = require('mysql2');

const pool = mysql.createPool({
  host: 'localhost',
  user: 'root',
  password: 'password',
  database: 'mydb'
});

module.exports = () => {
  pool.getConnection((err, conn) => {
    if (err) throw err;
    console.log("MySQL Connected");
    conn.release();
  });
};
EOF
      ENV_DB=""
      ;;
    *)
      DB_IMPORT=""
      ENV_DB=""
      ;;
  esac

  node -e "
  const fs=require('fs');
  const pkg=require('./package.json');
  pkg.scripts={start:'node server.js',dev:'nodemon server.js'};
  fs.writeFileSync('package.json',JSON.stringify(pkg,null,2));
  "

  cat <<EOF > server.js
const express = require('express');
const cors = require('cors');
require('dotenv').config();

$DB_IMPORT

const app = express();
app.use(cors());
app.use(express.json());

app.get('/', (req, res) => res.send('API running'));

app.listen(process.env.PORT || 5000, () => {
  console.log('Server running');
});
EOF

  cat <<EOF > .env
PORT=5000
$ENV_DB
EOF

  cd - > /dev/null
}

# ── EXECUTION ────────────────────────
mkdir -p "$PROJECT_PATH"
create_root_files

case $CHOICE in
  1)
    create_client
    create_admin
    create_server
    create_server_files
    ;;
  2)
    create_client
    ;;
  3)
    create_server
    create_server_files
    ;;
  4)
    create_admin
    ;;
esac

echo ""
success "Project created at: $PROJECT_PATH"

# ── OPEN IN VS CODE ──────────────────
if command -v code >/dev/null 2>&1; then
  code "$PROJECT_PATH"
fi1
