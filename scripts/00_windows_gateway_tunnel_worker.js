const fs = require("fs");
const net = require("net");
const path = require("path");
const { spawn } = require("child_process");

function parseArgs(argv) {
  const result = {};

  for (let index = 0; index < argv.length; index += 1) {
    const current = argv[index];
    if (!current.startsWith("--")) {
      continue;
    }

    const key = current.slice(2);
    const value = argv[index + 1];
    if (value === undefined || value.startsWith("--")) {
      throw new Error(`Missing value for ${current}`);
    }

    result[key] = value;
    index += 1;
  }

  return result;
}

function ensureParent(filePath) {
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
}

function logMessage(logPath, message) {
  ensureParent(logPath);
  fs.appendFileSync(logPath, `${new Date().toISOString()} ${message}\n`);
}

const args = parseArgs(process.argv.slice(2));
const statePath = args["state-path"];
const logPath = args["log-path"];
const bridgeScriptWslPath = args["bridge-script-wsl-path"];
const listenAddress = args["listen-address"];
const listenPort = Number(args["listen-port"]);
const wslTargetPort = Number(args["wsl-target-port"]);

if (!statePath || !logPath || !bridgeScriptWslPath || !listenAddress || !Number.isFinite(listenPort) || !Number.isFinite(wslTargetPort)) {
  throw new Error("Missing required tunnel worker arguments");
}

function writeState() {
  ensureParent(statePath);
  fs.writeFileSync(
    statePath,
    JSON.stringify(
      {
        pid: process.pid,
        startedAtUtc: new Date().toISOString(),
        listenAddress,
        listenPort,
        bridgeScriptWslPath,
        wslTargetPort,
      },
      null,
      2,
    ),
    "utf8",
  );
}

function removeState() {
  if (fs.existsSync(statePath)) {
    fs.rmSync(statePath, { force: true });
  }
}

function shutdown(server, code = 0) {
  server.close(() => {
    removeState();
    logMessage(logPath, "[worker] stopped");
    process.exit(code);
  });
}

const server = net.createServer((socket) => {
  logMessage(logPath, `[bridge] accepted connection for port ${wslTargetPort}`);

  const bridge = spawn(
    "wsl.exe",
    ["-e", "python3", bridgeScriptWslPath, String(wslTargetPort)],
    {
      stdio: ["pipe", "pipe", "pipe"],
      windowsHide: true,
    },
  );

  let cleanedUp = false;
  const cleanup = () => {
    if (cleanedUp) {
      return;
    }
    cleanedUp = true;
    socket.destroy();
    bridge.kill();
  };

  socket.on("error", (error) => {
    logMessage(logPath, `[bridge] socket error: ${error.message}`);
    cleanup();
  });

  bridge.on("error", (error) => {
    logMessage(logPath, `[bridge] worker error: ${error.message}`);
    cleanup();
  });

  bridge.stderr.on("data", (chunk) => {
    const message = chunk.toString("utf8").trim();
    if (message.length > 0) {
      logMessage(logPath, `[bridge] stderr: ${message}`);
    }
  });

  bridge.on("exit", (code, signal) => {
    if (code && code !== 0) {
      logMessage(logPath, `[bridge] worker exited with code ${code}`);
    }
    if (signal) {
      logMessage(logPath, `[bridge] worker terminated by signal ${signal}`);
    }
    if (!socket.destroyed) {
      socket.end();
    }
  });

  socket.on("close", () => {
    if (!bridge.stdin.destroyed) {
      bridge.stdin.end();
    }
  });

  bridge.stdout.on("end", () => {
    if (!socket.destroyed) {
      socket.end();
    }
  });

  socket.pipe(bridge.stdin);
  bridge.stdout.pipe(socket);
});

server.on("error", (error) => {
  logMessage(logPath, `[worker] fatal error: ${error.message}`);
  removeState();
  process.exit(1);
});

server.listen(listenPort, listenAddress, () => {
  writeState();
  logMessage(logPath, `[worker] listening on ${listenAddress}:${listenPort} and bridging to WSL loopback port ${wslTargetPort}`);
});

logMessage(logPath, "[worker] starting secure localhost tunnel");

process.on("SIGINT", () => shutdown(server));
process.on("SIGTERM", () => shutdown(server));