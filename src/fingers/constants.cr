module Fingers
  DISALLOWED_CHARS = /[cimq]/

  ALPHABET_MAP = {
    "qwerty":             "asdfqwerzxcvjklmiuopghtybn",
    "qwerty-homerow":     "asdfjklgh",
    "qwerty-left-hand":   "asdfqwerzcxv",
    "qwerty-right-hand":  "jkluiopmyhn",
    "azerty":             "qsdfazerwxcvjklmuiopghtybn",
    "azerty-homerow":     "qsdfjkmgh",
    "azerty-left-hand":   "qsdfazerwxcv",
    "azerty-right-hand":  "jklmuiophyn",
    "qwertz":             "asdfqweryxcvjkluiopmghtzbn",
    "qwertz-homerow":     "asdfghjkl",
    "qwertz-left-hand":   "asdfqweryxcv",
    "qwertz-right-hand":  "jkluiopmhzn",
    "dvorak":             "aoeuqjkxpyhtnsgcrlmwvzfidb",
    "dvorak-homerow":     "aoeuhtnsid",
    "dvorak-left-hand":   "aoeupqjkyix",
    "dvorak-right-hand":  "htnsgcrlmwvz",
    "colemak":            "arstqwfpzxcvneioluymdhgjbk",
    "colemak-homerow":    "arstneiodh",
    "colemak-left-hand":  "arstqwfpzxcv",
    "colemak-right-hand": "neioluymjhk",
  }

  BUILTIN_PATTERNS = {
    # before "ip", which is part of it. Other names are not told from file:line.
    "host-port": "(?<![\\w.\\-])(?:localhost|\\d{1,3}(?:\\.\\d{1,3}){3}|\\[[0-9a-fA-F:]+\\]):\\d{1,5}(?!\\w)",
    "ip":    "\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}",
    "uuid":  "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}",
    "mac":   "(?<![\\w:])(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}(?![\\w:])",
    # either all eight groups or a "::", and a digit, so that no time of day or
    # name::name is one
    "ipv6":  "(?<![\\w:.])(?=[a-fA-F:]*\\d)(?:(?:[0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}|(?:[0-9a-fA-F]{1,4}(?::[0-9a-fA-F]{1,4}){0,6})?::(?:[0-9a-fA-F]{1,4}(?::[0-9a-fA-F]{1,4}){0,6})?)(?:%\\w+)?(?:/\\d{1,3})?(?![\\w:])",
    "color": "#(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6})(?!\\w)",
    # a whole word with a digit in it: not the start of "feedback", nor "defaced"
    "sha":   "(?<!\\w)(?=[a-f]*\\d)[0-9a-f]{7,128}(?!\\w)",
    "digit": "[0-9]{4,}",
    # brackets only in pairs: the one before or after a URL is not part of it
    "url": "((https?://|git@|git://|ssh://|ftp://|file:///|wss?://|s3://|gs://|rediss?://|postgres(ql)?://|mysql://|mongodb(\\+srv)?://|amqps?://)(?:[^\\s()\\[\\]\"'<>`]|\\([^\\s()\"'<>`]*\\)|\\[[^\\s\\[\\]\"'<>`]*\\])+(?<![.,;:!?*]))",
    # A part can have [brackets]. What comes before the first slash is only
    # tried where it starts, as long lines without one take too long otherwise.
    "path": "((?:(?<![.\\w\\-~\\$@])(?:[.\\w\\-~\\$@]|\\[[.\\w\\-]+\\])(?:[.\\w\\-~\\$@+%]++|\\[[.\\w\\-]+\\])*+)?(/(?:[.\\w\\-@+%]|\\[[.\\w\\-]+\\])+)+/?(?<![\\w\\-@]\\.))",
    "hex": "(0x[0-9a-fA-F]+)",
    # a type and a name: "services" or "node_modules" alone are words
    "kubernetes": "(?<![\\w.\\-])(deployment\\.app|binding|componentstatuse|configmap|endpoint|event|limitrange|namespace|node|persistentvolumeclaim|persistentvolume|pod|podtemplate|replicationcontroller|resourcequota|secret|serviceaccount|service|mutatingwebhookconfiguration\\.admissionregistration\\.k8s\\.io|validatingwebhookconfiguration\\.admissionregistration\\.k8s\\.io|customresourcedefinition\\.apiextension\\.k8s\\.io|apiservice\\.apiregistration\\.k8s\\.io|controllerrevision\\.apps|daemonset\\.apps|deployment\\.apps|replicaset\\.apps|statefulset\\.apps|tokenreview\\.authentication\\.k8s\\.io|localsubjectaccessreview\\.authorization\\.k8s\\.io|selfsubjectaccessreviews\\.authorization\\.k8s\\.io|selfsubjectrulesreview\\.authorization\\.k8s\\.io|subjectaccessreview\\.authorization\\.k8s\\.io|horizontalpodautoscaler\\.autoscaling|cronjob\\.batch|job\\.batch|certificatesigningrequest\\.certificates\\.k8s\\.io|events\\.events\\.k8s\\.io|daemonset\\.extensions|deployment\\.extensions|ingress\\.extensions|networkpolicies\\.extensions|podsecuritypolicies\\.extensions|replicaset\\.extensions|networkpolicie\\.networking\\.k8s\\.io|poddisruptionbudget\\.policy|clusterrolebinding\\.rbac\\.authorization\\.k8s\\.io|clusterrole\\.rbac\\.authorization\\.k8s\\.io|rolebinding\\.rbac\\.authorization\\.k8s\\.io|role\\.rbac\\.authorization\\.k8s\\.io|storageclasse\\.storage\\.k8s\\.io)[a-z]*/[[:alnum:]_#$%&+=/@-]+",
    # Matches deployment-managed pod names like "nginx-deployment-66b6c48dd5-7xb2r".
    # K8s generates hashes using a restricted alphabet (no vowels, no 0/1/3)
    # to avoid accidental profanity: "bcdfghjklmnpqrstvwxz2456789"
    # See: https://github.com/kubernetes/apimachinery/blob/master/pkg/util/rand/rand.go
    "kubernetes-pod": "(?<![a-z0-9-])[a-z][a-z0-9-]*[a-z0-9]-[bcdfghjklmnpqrstvwxz2456789]{5,10}-[bcdfghjklmnpqrstvwxz2456789]{5}",
    # what comes in brackets after a submodule is not its name
    "git-status": "(?:(?:modified|deleted|deleted by us|new file): +|renamed: +.+ -> )(?<match>.+?)(?= \\((?:new commits|modified content|untracked content)|\\n|$)",
    "git-status-branch": "Your branch (?:is (?:up to date with|ahead of|behind)|and) '(?<match>[^']+)'",
    "diff": "(---|\\+\\+\\+) [ab]/(?<match>.*)",
    # JIRA-123, but not UTF-8
    "ticket": "(?<![\\w\\-])(?!(?:UTF|SHA|ISO|RFC|AES|RSA|ANSI)-)[A-Z][A-Z0-9]+-\\d+(?![\\w\\-])",
    "arn": "arn:aws[\\w\\-]*:[\\w\\-]*:[\\w\\-]*:\\d*:[\\w\\-:/.*+=@]+(?<![.:])",
    # its name and version, name@1.2.3
    "package": "(?<![\\w/@.\\-])(?:@[\\w.\\-]+/)?\\w[\\w.\\-]*@v?\\d+(?:\\.\\d+)+(?:[\\-+][\\w.\\-]*\\w)?",
    # one with spaces, so that only the quotes tell where it ends
    "quoted-path": "[\"'](?<match>(?:~|\\.{1,2})?/[^\"'\\s]*(?: [^\"'\\s]+)+)[\"']",
    "email": "(?<![\\w.+\\-])[\\w.+\\-]+@[\\w\\-]+(?:\\.[\\w\\-]+)+",
    # the files in the pane's directory: see FileNames
    "file": "",
  }

  COPY_ACTION = ":copy:"
  PASTE_ACTION = ":paste:"
  OPEN_ACTION = ":open:"
  JUMP_ACTION = ":jump:"
  COPY_LINE_ACTION = ":copy-line:"
  SELECT_ACTION = ":select:"

  ACTIONS = [COPY_ACTION, PASTE_ACTION, OPEN_ACTION, JUMP_ACTION, COPY_LINE_ACTION, SELECT_ACTION]

  ANSI_RESET = "\e[0m"
end
