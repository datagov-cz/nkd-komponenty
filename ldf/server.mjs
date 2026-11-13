import { spawn } from "node:child_process";
import fileSystem from "node:fs";
import os from "node:os";

import express from "express";

const __dirname = import.meta.dirname;

const configuration = {
  ldf: {
    // HTTP port for Linked Data Fragments server.
    port: parseInt(process.env.LDF_PORT ?? 3000),
    // Number of worker threads.
    workers: parseInt(process.env.LDF_WORKERS ?? 4),
    // Time in milliseconds to wait for ldf-server to exit after SIGTERM on reload.
    restartTimeout: parseInt(process.env.LDF_RESTART_TIMEOUT ?? 60000),
    // Configuration from env. variables.
    config: filterKeysWithPrefix(process.env, "LDF_"),
    // Path to ldf-server configuration.
    configurationFilePath: null,
  },
  host: {
    port: parseInt(process.env.PORT ?? 5000),
    token: process.env.RELOAD_TOKEN ?? "",
  },
};

function filterKeysWithPrefix(object, prefix) {
  const filtered = {};
  for (const [key, value] of Object.entries(object)) {
    if (key.startsWith(prefix)) {
      filtered[key] = value;
    }
  }
  return filtered;
}

const state = {
  // When reloading we need to delete files and restart the ldf-server.
  reloading: false,
  // Set when the application is shutting down.
  shuttingDown: false,
  // Holds ldf-server.
  ldfProcess: null,
};

(async function main() {
  // Node.js running as PID 1 ignores signals without a handler,
  // so we need to handle them to stop on "docker stop".
  process.on("SIGTERM", shutdown);
  process.on("SIGINT", shutdown);
  //
  configuration.ldf.configurationFilePath =
    await prepareConfiguration(configuration.ldf);
  startLinkedDataFragmentServer();
  startHttpServer();
})();

function shutdown(signal) {
  console.log(`${timestamp()} Received ${signal}, stopping.`);
  if (state.shuttingDown) {
    return;
  }
  state.shuttingDown = true;
  if (state.ldfProcess === null) {
    // The ldf-server has not been started yet.
    process.exit(0);
  }
  // The close handler terminates the main process once ldf-server exits.
  state.ldfProcess.kill("SIGTERM");
  // Do not wait forever for ldf-server.
  setTimeout(() => {
    console.error(`${timestamp()} The ldf did not exit within ${configuration.ldf.restartTimeout} ms, terminating main process.`);
    process.exit(1);
  }, configuration.ldf.restartTimeout).unref();
}

async function prepareConfiguration(ldf) {
  // We can do sync operation here.
  const sourcePath = __dirname + "/configuration.template.json";
  const template = JSON.parse(fileSystem.readFileSync(sourcePath, "utf8"));
  // Update
  const instance = replaceTemplates(template, ldf.config);
  // Write
  const targetPath = __dirname + "/configuration.json";
  fileSystem.writeFileSync(
    targetPath,
    JSON.stringify(instance, null, 2),
    { encoding: "utf8" },
  );
  return targetPath;
}

/**
 * Replace all occurrences of "{KEY}" in given JavaScript object.
 *
 * @param {any} value
 */
function replaceTemplates(value, replacements) {
  if (value == null || undefined) {
    return value;
  } else if (Array.isArray(value)) {
    return value.map(item => replaceTemplates(item, replacements));
  } else if (typeof value === "object") {
    const result = {};
    for (const [key, keyValue] of Object.entries(value)) {
      result[key] = replaceTemplates(keyValue, replacements);
    }
    return result;
  } else if (typeof value === "string") {
    let result = value;
    // Replace all occurrences of {KEY} with corresponding values
    for (const [key, value] of Object.entries(replacements)) {
      const pattern = new RegExp(`\\{${key}\\}`, "g");
      result = result.replace(pattern, value);
    }
    return result;
  } else {
    // Other primitive values.
    return value;
  }
}

function startLinkedDataFragmentServer() {
  const configurationFilePath = configuration.ldf.configurationFilePath;
  const port = configuration.ldf.port;
  const workerCount = configuration.ldf.workers

  console.log(`${timestamp()} Starting LDF server.`,
    configurationFilePath, port, workerCount);
  const ldfProcess = spawn("node", [
    "./node_modules/@ldf/server/bin/ldf-server",
    configurationFilePath, port, workerCount,
  ], {
    cwd: __dirname,
  });

  ldfProcess.stdout.on("data", (data) => {
    console.log(`${timestamp()} ldf:stdout: ${data.toString().trim()}`);
  });

  ldfProcess.stderr.on("data", (data) => {
    console.error(`${timestamp()} ldf:stderr: ${data.toString().trim()}`);
  });

  ldfProcess.on("close", (code, signal) => {
    console.log(`${timestamp()} ldf: Child process exited with code '${code}' and signal '${signal}'.`);
    if (state.shuttingDown) {
      // The stop was requested, so this is not a failure.
      process.exit(0);
    } else if (state.reloading) {
      // This is part of the reload.
      return;
    } else {
      console.log(`${timestamp()} Terminating main process.`)
      // When killed by a signal, code is null.
      // Use the shell convention 128 + signal number.
      process.exit(code ?? 128 + (os.constants.signals[signal] ?? 0));
    }
  });

  state.ldfProcess = ldfProcess;
  // If we were reloading now we are done.
  state.reloading = false;
};

function timestamp() {
  return '[' + new Date().toISOString() + ']';
}

function startHttpServer() {
  const app = express();

  // We need to use GET as LP:ETL does not work well with POST.
  app.get("/api/reload", (req, res) => {
    const token = req.query.token ?? "";
    if (token !== configuration.host.token) {
      const unauthorized_code = 401;
      res.status(unauthorized_code).send();
      return;
    }
    restartLinkedDataFragmentServer();
    res.send();
  });

  app.listen(configuration.host.port, () => {
    const port = configuration.host.port;
    console.log(`${timestamp()} Control HTTP server listening on port ${port}.`);
    if (configuration.host.token === "") {
      console.warn(`${timestamp()} RELOAD_TOKEN is empty, reload is unprotected.`);
    }
  });

}

async function restartLinkedDataFragmentServer() {
  // We originally just use SIGHUP for @ldf/server to restart.
  // See https://www.npmjs.com/package/ldf-server
  // Quote: If you send the server a SIGHUP signal it will reload by replacing its workers.
  // But sometimes the @ldf/server use all memory and crashed.
  // As a solution we just restart the whole server manually.
  // Stop, remove the index, restart.
  console.log(`${timestamp()} Executing reload.`);
  if (state.reloading) {
    // We are already reloading!
    console.error(`${timestamp()} Reload ignored as we are reloading already.`)
    return;
  }
  if (state.shuttingDown) {
    console.error(`${timestamp()} Reload ignored as we are shutting down.`)
    return;
  }
  // This tell us that it is ok if the ldf-server process ends.
  state.reloading = true;
  // Wait for the old process to exit, but at most restartTimeout.
  const exited = new Promise(resolve =>
    state.ldfProcess.once("close", () => resolve(true)));
  let timer;
  const timedOut = new Promise(resolve => {
    timer = setTimeout(
      () => resolve(false),
      configuration.ldf.restartTimeout);
  });
  // Try to terminate the old process.
  console.log(`${timestamp()} Sending SIGTERM to ldf.`);
  state.ldfProcess.kill("SIGTERM");
  const hasExited = await Promise.race([exited, timedOut]);
  clearTimeout(timer);
  await removeIndexFile();
  if (!hasExited) {
    // The @ldf/server has not exited in time.
    // We shutdown whole application.
    console.error(`${timestamp()} The ldf did not exit within ${configuration.ldf.restartTimeout} ms, terminating main process.`);
    process.exit(1);
  }
  if (state.shuttingDown) {
    // Shutdown was requested during the reload, do not start a new process.
    console.log(`${timestamp()} Terminating main process`)
    process.exit(0);
  }
  // Start the server again.
  startLinkedDataFragmentServer();
}

async function removeIndexFile() {
  // Index file name is derived from 'hdtFile' in configuration.template.json.
  const indexFile = "/data/nkod.hdt.index.v1-1";
  try {
    await fileSystem.promises.unlink(indexFile);
    console.log(`${timestamp()} Index file "${indexFile}" has been removed.`);
  } catch (error) {
    console.error(`${timestamp()} Can't remove index file "${indexFile}".`, error.message);
  }
}
