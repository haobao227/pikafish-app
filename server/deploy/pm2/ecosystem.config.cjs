const path = require('node:path');

const serverRoot = path.resolve(__dirname, '..', '..');

module.exports = {
  apps: [
    {
      name: 'pikafish-analysis-server',
      cwd: serverRoot,
      script: 'dist/index.js',
      interpreter: 'node',
      instances: 1,
      exec_mode: 'fork',
      autorestart: true,
      watch: false,
      max_restarts: 20,
      restart_delay: 2000,
      exp_backoff_restart_delay: 2000,
      max_memory_restart: '512M',
      out_file: path.join(serverRoot, 'logs', 'pikafish-analysis-out.log'),
      error_file: path.join(serverRoot, 'logs', 'pikafish-analysis-error.log'),
      log_date_format: 'YYYY-MM-DD HH:mm:ss Z',
      env: {
        NODE_ENV: 'production'
      }
    }
  ]
};
