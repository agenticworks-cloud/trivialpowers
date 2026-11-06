<!-- local: sean — whole file is a trivialpowers addition -->
# Sequence Diagrams in a Written Design

Every design involving more than one component carries one to three ASCII
sequence diagrams of its main flows.

- One column per component, named at the top.
- Labeled arrows: `|-- request ---->|` and `|<-- response ----|`.
- `[condition]` lines mark alternatives (`[reachable]`, `[unreachable: warn]`).
- Include the failure path that matters most.
- Draw them while writing the design, before the builder check, and keep
  them in step with the text: the builder check compares the two.

Example (a CI job routing package installs through a registry proxy):

```
 CI job            proxy-setup                registry-proxy.example.com   policy service   upstream registry
   |                     |                            |                        |              |
   |-- run ------------->|                            |                        |              |
   |                     |-- GET /pkg/left-pad (probe)->|                      |              |
   |                     |<-- 200 --------------------|                        |              |
   |                     | [reachable]                |                        |              |
   |<-- export PIP_INDEX_URL=https://registry-proxy.example.com/pypi/simple/   |              |
   |                     | [unreachable: warn]        |                        |              |
   |<-- warning; exports nothing (build continues uncovered)                   |              |
   |-- pip install requests  (unchanged) ------------>|                        |              |
   |                     |                            |-- package check ------>|              |
   |                     |                            |<-- allow / block ------|              |
   |                     |                            |-- fetch (if allowed) ---------------->|
```
