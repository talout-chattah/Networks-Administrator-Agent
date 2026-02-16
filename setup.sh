#!/bin/bash
set -e

echo "=== MCP Deployment Setup ==="

# 1. Check Docker Installation
if ! command -v docker &> /dev/null; then
    echo "Error: Docker is not installed."
    echo "Please install Docker first:"
    echo "  sudo apt-get update && sudo apt-get install docker.io docker-compose"
    exit 1
fi
echo "Docker is installed"

# 2. Check/Install Gemini CLI
CLI_PKG="@google/gemini-cli"
if ! command -v gemini &> /dev/null; then
    echo "Installing Gemini CLI..."
    if command -v npm &> /dev/null; then
        sudo npm install -g "$CLI_PKG"
        echo "Gemini CLI installed"
    else
        echo "Error: npm not found. Please install Node.js/npm first."
        exit 1
    fi
else
    echo "Gemini CLI already installed"
fi

# 3. Start Batfish container (required for Verifier)
echo "Starting Batfish container..."
# Remove old container if exists
docker rm -f batfish 2>/dev/null || true
docker run -d --name batfish -p 9996:9996 -p 9997:9997 -p 9998:9998 batfish/allinone:latest
echo "Waiting 5 seconds for Batfish to initialize..."
sleep 5

# 4. Build and Start MCP Containers
echo "Building and starting MCP Docker containers..."
if docker compose version &> /dev/null; then
    docker compose up -d --build
elif command -v docker-compose &> /dev/null; then
    docker-compose up -d --build
else
    echo "Docker Compose is not installed."
    echo "Install with: sudo apt-get install docker-compose-plugin"
    exit 1
fi

echo "Waiting for containers to be ready..."
sleep 2

# 5. Generate Gemini settings
SETTINGS_DIR="$HOME/.gemini"
SETTINGS_FILE="$SETTINGS_DIR/settings.json"
mkdir -p "$SETTINGS_DIR"
BACKUP_FILE="$SETTINGS_FILE.bak.$(date +%s)"

if [ -f "$SETTINGS_FILE" ]; then
    echo "Backing up existing settings to $BACKUP_FILE"
    cp "$SETTINGS_FILE" "$BACKUP_FILE"
fi

echo "Generating $SETTINGS_FILE..."
cat > "$SETTINGS_FILE" <<EOF
{
  "security": {
    "auth": {
      "selectedType": "oauth-personal"
    }
  },
  "mcpServers": {
    "ssh": {
      "command": "npx",
      "args": [
        "-y",
        "@idletoaster/ssh-mcp-server@latest"
      ],
      "env": {}
    },
    "verifier": {
      "command": "docker",
      "args": ["exec", "-i", "mcp-toolbox", "python", "/app/servers/verifier/server.py"],
      "env": {}
    },
    "deployer": {
        "command": "docker",
        "args": ["exec", "-i", "mcp-toolbox", "python", "/app/servers/deployer/server.py"],
        "env": {}
    },
    "observer": {
        "command": "docker",
        "args": ["exec", "-i", "mcp-toolbox", "python", "/app/servers/observer/server.py"],
        "env": {}
    },
    "librarian": {
        "command": "docker",
        "args": ["exec", "-i", "mcp-toolbox", "python", "/app/servers/librarian/server.py"],
        "env": {}
    },
    "ipam": {
        "command": "docker",
        "args": ["exec", "-i", "mcp-toolbox", "python", "/app/servers/ipam/server.py"],
        "env": {}
    },
    "auditor": {
        "command": "docker",
        "args": ["exec", "-i", "mcp-toolbox", "python", "/app/servers/auditor/server.py"],
        "env": {}
    },
    "traffic_gen": {
        "command": "docker",
        "args": ["exec", "-i", "mcp-toolbox", "python", "/app/servers/traffic_gen/server.py"],
        "env": {}
    }
  }
}
EOF

echo "=== Setup Complete ==="
echo "You can now use the Gemini CLI with your Dockerized MCP servers."
echo "Try running: gemini"