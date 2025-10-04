module.exports = {
  apps: [{
    name: "quants-cafe",
    script: "node",
    args: "--loader ts-node/esm server/index.ts",
    instances: "max",
    exec_mode: "cluster",
    env: {
      NODE_ENV: "production",
      HOST: "0.0.0.0",
      PORT: 3000
    },
    error_file: "./logs/error.log",
    out_file: "./logs/out.log",
    merge_logs: true,
    time: true,
    max_memory_restart: "1G",
    watch: false,
    ignore_watch: ["node_modules", "logs"],
    env_production: {
      NODE_ENV: "production"
    }
  }]
};
