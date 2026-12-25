module.exports = {
  apps: [
    {
      name: 'leasell-api',
      script: './src/server.js',
      node_args: '--max-old-space-size=4096',
      env: {
        NODE_ENV: 'production',
        PORT: 3001,
      },
    },
  ],
};
