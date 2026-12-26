if (process.argv[2] === "worker") require("./worker.cjs");
else require("./host.cjs");
