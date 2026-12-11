"""Times tmux-fingers binaries in private tmux servers, in turn."""

import glob
import os
import shlex
import shutil
import socket
import subprocess
import tempfile
import threading
import time

COLUMNS, LINES = 200, 50
WARMUP = 3
TIMEOUT = 20


def screens():
    """Screens to hint, the same in every run."""
    prose = [f"line {i % 10} of ordinary prose with next to nothing in it to pick" for i in range(LINES - 1)]
    prose[6] = "see /usr/share/doc/one for https://example.com/two"
    dense = [
        " ".join(f"{(i * 12 + j) * 2654435761 + 1048576:012x}" for j in range(12)) + " " for i in range(LINES - 1)
    ]
    wide = [f"最終形 {i:02d} /tmp/日本/file{i:02d}.txt\ttab" for i in range(LINES - 1)]
    # tmux keeps 2,000 lines
    history = [f"-rw-r--r-- /usr/share/doc/{i}/file.txt 10.0.0.{i % 250} {i * 2654435761 + 1048576:012x}" for i in range(1900)]
    return {"sparse": prose, "dense": dense, "wide": wide, "history": history}


class Server:
    """A tmux server for one binary, whose pane shows a file."""

    def __init__(self, directory, name, binary, file, attached=False, options=()):
        self.binary = binary
        self.sockets = [os.path.join(directory, f"{name}.{kind}") for kind in ("inner", "outer")]
        # nothing of the user's: not their server, state, shell history or editor
        self.env = {key: value for key, value in os.environ.items() if key not in ("TMUX", "TMUX_PANE", "EDITOR", "VISUAL")}
        state = os.path.join(directory, "state")
        # 2.7.1 and older look for the state directory in XDG_DATA_HOME
        self.env |= dict(XDG_STATE_HOME=state, XDG_DATA_HOME=state, SHELL="/bin/sh", TERM="screen-256color", SHELL_HISTORY="off", HISTFILE="")

        size = ["-x", str(COLUMNS), "-y", str(LINES)]
        shown = f"{file}.{name}.shown"
        command = f"cat {shlex.quote(file)}; touch {shlex.quote(shown)}; exec cat > /dev/null"
        self.tmux("-f", "/dev/null", "new-session", "-d", *size, command)
        self.tmux("set", "-g", "@fingers-use-system-clipboard", "0")
        for option, value in options:
            self.tmux("set", "-g", option, value)
        if attached:
            self.tmux("set", "-g", "status", "off")
        else:
            # stops once the hints are on the screen
            self.tmux("set", "-g", "@fingers-benchmark-mode", "1")
        try:
            self.tmux("run-shell", f"{shlex.quote(binary)} load-config")
        except subprocess.CalledProcessError:
            # an old version that does not know the options goes on without
            if not options:
                raise

        self.pane, pid = self.tmux("display-message", "-p", "#{pane_id} #{pid}").split()
        self.state = os.path.join(state, "tmux-fingers", f"tmux-{pid}")
        if attached:
            attach = f"TMUX= tmux -S {shlex.quote(self.sockets[0])} attach"
            self.tmux("-f", "/dev/null", "new-session", "-d", *size, attach, server=1)
            self.tmux("set", "-g", "status", "off", server=1)
            wait_until(lambda: self.tmux("list-clients"))
        wait_until(lambda: os.path.exists(shown))
        # tmux may still be reading what cat wrote
        time.sleep(0.5)
        # what a binding's run-shell would have
        self.env["TMUX"] = f"{self.sockets[0]},{pid},0"

    def tmux(self, *args, server=0):
        done = subprocess.run(["tmux", "-S", self.sockets[server], *args], env=self.env, check=True, text=True, stdout=subprocess.PIPE)
        return done.stdout.strip()

    def stop(self):
        for path in self.sockets:
            subprocess.run(["tmux", "-S", path, "kill-server"], env=self.env, stderr=subprocess.DEVNULL)

    def clean(self):
        """Benchmark mode stops with the panes swapped: keeps only the real one."""
        for pane in self.tmux("list-panes", "-a", "-F", "#{pane_id}").split():
            if pane != self.pane:
                self.tmux("kill-pane", "-t", pane)

    def forget_hints(self):
        for path in glob.glob(os.path.join(self.state, "*-[0-9]*")):
            os.remove(path)

    def time(self, *args, after_start=None):
        """Milliseconds a tmux-fingers command takes."""
        with open(os.path.join(os.path.dirname(self.sockets[0]), "errors"), "w+") as errors:
            begin = time.perf_counter()
            process = subprocess.Popen([self.binary, *args], env=self.env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=errors)
            # not wait(timeout=...), which polls with longer and longer pauses
            limit = threading.Timer(TIMEOUT, process.kill)
            limit.start()
            try:
                if after_start:
                    after_start(process)
                status = process.wait()
            finally:
                limit.cancel()
                process.kill()
            taken = (time.perf_counter() - begin) * 1000
            if status:
                errors.seek(0)
                raise SystemExit(f"bench: {self.binary} {shlex.join(args)} failed with {status}\n{errors.read()}")
        return taken

    def leave(self, process):
        """Sends the exit key as soon as fingers mode can take it."""
        path = os.path.join(self.state, "fingers.sock")

        def sent():
            if process.poll() is not None:
                raise SystemExit("bench: fingers mode ended by itself")
            with socket.socket(socket.AF_UNIX) as client:
                try:
                    client.connect(path)
                except OSError:
                    return False
                client.sendall(b"exit\n")
                return True

        wait_until(sent, 0.0005)


def wait_until(condition, pause=0.05):
    deadline = time.monotonic() + TIMEOUT
    while not condition():
        if time.monotonic() > deadline:
            raise SystemExit("bench: waited too long")
        time.sleep(pause)


def start(server):
    server.clean()
    return server.time("start", server.pane)


def start_cold(server):
    server.forget_hints()
    return start(server)


def load_config(server):
    return server.time("load-config")


def matches(server):
    return server.time("matches", server.pane)


def whole_use(server):
    return server.time("start", server.pane, after_start=server.leave)


def floats():
    """Whether this tmux has floating panes."""
    listed = subprocess.run(["tmux", "list-commands", "-F", "#{command_list_name}"], text=True, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    return "new-pane" in listed.stdout.split()


FLOATING = [("@fingers-floating-pane", "1")]

# screen, what is timed, whether it needs a client, options
CASES = {
    "start-sparse": ("sparse", start, False, []),
    "start-dense": ("dense", start, False, []),
    "start-dense-cold": ("dense", start_cold, False, []),
    "start-wide": ("wide", start, False, []),
    "load-config": ("sparse", load_config, False, []),
    "matches": ("history", matches, False, []),
    "whole-use": ("dense", whole_use, True, []),
    "whole-use-floating": ("dense", whole_use, True, FLOATING),
}


def in_turn(subjects, runs):
    """(round, subject) for each run, each round starting with the next subject."""
    for turn in range(runs):
        shift = turn % len(subjects)
        for subject in subjects[shift:] + subjects[:shift]:
            yield turn, subject


def measure(binaries, runs):
    """For each binary {case: [milliseconds]}; the nth times were taken together."""
    results = [{} for _ in binaries]
    directory = tempfile.mkdtemp(prefix="fb-")
    try:
        for name, lines in screens().items():
            with open(os.path.join(directory, name), "w") as out:
                out.write("\n".join(lines) + "\n")

        for case, (screen, timed, attached, options) in CASES.items():
            if options == FLOATING and not floats():
                continue
            servers = []
            try:
                for index, binary in enumerate(binaries):
                    name = f"{case}.{index}"
                    servers.append(Server(directory, name, os.path.realpath(binary), os.path.join(directory, screen), attached, options))
                for turn, index in in_turn(list(range(len(servers))), WARMUP + runs):
                    taken = timed(servers[index])
                    if turn >= WARMUP:
                        results[index].setdefault(case, []).append(taken)
            finally:
                for server in servers:
                    server.stop()
    finally:
        shutil.rmtree(directory, ignore_errors=True)
    return results
