# DevContainer for Safe Testing

This devcontainer provides an isolated, safe environment for testing `bin/console` and other potentially dangerous features of ChaosToTheRescue.

## Why Use This?

The `bin/console` script:
- Auto-configures with API keys from environment variables
- Enables `auto_define_methods` (executes generated code automatically)
- Enables `allow_everything!` (any method name allowed)
- Makes real API calls that cost money

**Devcontainer Benefits:**
- ✅ Isolated from your host system
- ✅ Can't accidentally harm your local files
- ✅ Easy to reset/rebuild
- ✅ Reproducible environment
- ✅ Can limit network access
- ✅ Safe for experimentation
- ✅ Uses Ruby 4.0 (matches latest Ruby)

## Setup Options

### Option 1: Using VS Code (Recommended)

1. Install the [Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)
2. Open this project in VS Code
3. Click the popup "Reopen in Container" or:
   - Press `F1`
   - Select "Dev Containers: Reopen in Container"
4. Wait for the container to build (first time only)
5. Run `bin/console` in the terminal

### Option 2: Using Docker Directly

```bash
# Build the container
docker build -t chaos-test -f .devcontainer/Dockerfile.standalone .

# Run with API keys (makes real API calls - costs money!)
docker run -it --rm \
  -v $(pwd):/workspaces/chaos_to_the_rescue \
  -w /workspaces/chaos_to_the_rescue \
  -e OPENAI_API_KEY="sk-..." \
  -e ANTHROPIC_API_KEY="sk-ant-..." \
  chaos-test

# Or run WITHOUT network access (no API calls possible)
docker run -it --rm --network=none \
  -v $(pwd):/workspaces/chaos_to_the_rescue \
  -w /workspaces/chaos_to_the_rescue \
  chaos-test
```

### Option 3: Docker Compose

```bash
# Copy the example env file
cp .devcontainer/.env.example .devcontainer/.env

# Edit .env and add your API keys (optional)
# vim .devcontainer/.env

# Start the container
docker compose -f .devcontainer/docker-compose.yml up -d

# Attach to it
docker compose -f .devcontainer/docker-compose.yml exec chaos bash

# Inside the container
bin/console
```

## API Key Management

### Recommended: Use `.env.devcontainer` (gitignored)

```bash
# Create the file
cat > .devcontainer/.env.devcontainer <<EOF
OPENAI_API_KEY=sk-proj-...
ANTHROPIC_API_KEY=sk-ant-...
EOF

# The devcontainer will auto-load this file
```

### Alternative: Set in devcontainer.json

Edit `.devcontainer/devcontainer.json` and add to `containerEnv`:

```json
"containerEnv": {
  "OPENAI_API_KEY": "sk-...",
  "ANTHROPIC_API_KEY": "sk-ant-..."
}
```

**⚠️ Warning:** Don't commit API keys to git!

## Network Isolation (Ultra-Safe Mode)

To prevent any network access (blocks API calls):

1. Edit `.devcontainer/devcontainer.json`
2. Uncomment the `runArgs` line:
   ```json
   "runArgs": ["--network=none"],
   ```
3. Rebuild the container

**In this mode:**
- ✅ No API calls possible (no costs)
- ✅ Maximum isolation
- ❌ Can't test actual LLM features
- ✅ Can test configuration, patterns, allowlists, etc.

## Testing Without Real API Calls

You can test most functionality without making API calls:

```ruby
# In bin/console

# Test configuration
ChaosToTheRescue.configuration.enabled
ChaosToTheRescue.configuration.model

# Test allowlist patterns
ChaosToTheRescue.configuration.allow_everything!
ChaosToTheRescue.configuration.allowed_method_name_patterns

# Test method name matching
config = ChaosToTheRescue.configuration
config.allowed_method_name_patterns = [/^calc_/]
config.method_name_allowed?(:calc_sum)  # true
config.method_name_allowed?(:delete_everything)  # false

# Disable auto-execution to see generated code
ChaosToTheRescue.configuration.auto_define_methods = false
ChaosToTheRescue.configuration.log_level = :debug
```

## Cleanup

### VS Code
- `F1` → "Dev Containers: Rebuild Container" (clean rebuild)
- `F1` → "Remote: Close Remote Connection" (exit)

### Docker
```bash
# Stop and remove
docker compose -f .devcontainer/docker-compose.yml down

# Remove volumes
docker compose -f .devcontainer/docker-compose.yml down -v

# Clean everything
docker system prune -a
```

## Troubleshooting

### Container won't start
```bash
# Check Docker is running
docker ps

# Rebuild from scratch
docker compose -f .devcontainer/docker-compose.yml build --no-cache
```

### Bundle install fails
```bash
# Inside container
bundle config set --local path 'vendor/bundle'
bundle install
```

### API calls not working
- Check API keys are set: `echo $OPENAI_API_KEY`
- Check network isn't disabled: `ping google.com`
- Check `config.enabled = true` in console

### Want to test with a mock LLM
Consider adding a mock mode to the gem itself (see FEATURES.md)

## Security Notes

Even in a container:
- ✅ Generated code runs in isolation
- ✅ File system access limited to mounted workspace
- ✅ Network can be disabled
- ⚠️ Container shares host kernel (not a VM)
- ⚠️ Mounted files can be modified
- ⚠️ API keys are visible in container

**Best Practices:**
1. Use test API keys with limited budgets
2. Enable network isolation when possible
3. Review generated code before copying to host
4. Don't mount sensitive directories
5. Rebuild container regularly for fresh state

## Ruby Version

This devcontainer uses **Ruby 4.0** (official ruby:4.0 image) to match the latest Ruby version and ensure forward compatibility testing.
