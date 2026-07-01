---
description: >-
  Overview and reference for the `modulon` Python package — a config-driven,
  graph-backed component and dependency-injection framework (pydantic v2, asyncio).
  Use when the user asks how modulon works, about `modulon.Graph`,
  `AbstractFactory`, `AbstractComponent`, `@requires`, namespaces/subgraphs, the
  node lifecycle, or how a graph is materialized from a JSON object / Python dict
  via `Graph.from_config`. Also use when writing or debugging a modulon factory or
  component.
---

# modulon

`modulon` is a **config-driven, graph-backed component framework for software
design and dependency injection**. You describe a system as a JSON object (or
Python `dict`); modulon imports the classes named in that config, validates their
arguments, wires up dependencies between them, and starts everything in the
correct order. The result is a `Graph` you call at runtime to obtain fully
configured objects.

> **Use this doc as the canonical overview.** When the `modulon` source is present
> in the working tree (`src/modulon/…`), confirm specifics against it — this file
> summarizes it but the code is authoritative.

- Package: `modulon` (PyPI name `modulon`), source under `src/modulon/`.
- Requires Python ≥ 3.11, depends on `pydantic>=2.9`.
- Public entry point: `from modulon import Graph`.
- Abstract base classes live in `modulon.graph`:
  `from modulon.graph import AbstractFactory, AbstractComponent, requires`.
  (Note: `modulon.__init__` re-exports **only** `Graph`; the bases come from
  `modulon.graph`, not `modulon` directly.)

---

## The three objects

### `Graph`  (`modulon.core.graph.Graph`, exported as `modulon.Graph`)

A `Graph` is a **collection of factories** materialized from a config dict. It is
a subclass of `Lookup` (a `dict` keyed by namespace), so factories are reachable
as attributes: `graph.log`, `graph.date`, `graph.event.sender`, …

- Built with the async classmethod `await Graph.from_config(config)`.
- `graph.<namespace>` returns the factory registered at that namespace.
- Factories are **callables** — you invoke them to get objects/values
  (`graph.log("name")`, `graph.date()`, `graph.event.sender(MyEvent)`).
- `await graph.run()` runs every factory's runtime (`_run`) concurrently.

### `AbstractFactory`  (`modulon.graph.AbstractFactory`)

A **factory is a top-level node in the graph, uniquely identified by its
namespace.** All user factories subclass this. Key points:

- Declare the namespace with the class keyword `node_namespace="..."`:
  `class MyFactory(AbstractFactory, node_namespace="abc"): ...`. The config key
  **must** match this namespace or `Graph.from_config` raises
  `FactoryInvalidNamespaceError`.
- A factory is a pydantic `BaseModel` — any extra keys in its config become
  validated model fields.
- Factories carry a logger (`self.log`) and depend on `"log"` by default
  (`AbstractFactory` is decorated `@requires("log")`).
- Factories build components via `await self._create_component(SomeComponent, **cfg)`.
- Implement `_setup()` (async, one-time init) and `_run()` (async, long-running
  work) unless suppressed with `skip_setup=True` / `skip_run=True`.
- Usually implement `__call__` — this is how callers obtain objects from the
  factory at runtime.

> **`log` is special.** The `log` factory can't depend on itself, so log
> factories subclass `AbstractNoLogFactory` (no `@requires("log")`, no `.log`)
> instead of `AbstractFactory`. `Graph.from_config` exempts the `log` namespace
> from the "must subclass `AbstractFactory`" check.

### `AbstractComponent`  (`modulon.graph.AbstractComponent`)

**Components are nodes created *by* factories** (not registered directly in the
config). Like factories they are pydantic models decorated `@requires("log")`
with a `.log` logger, and they access their dependencies through `.dep`.

- A component's dependencies must be a **subset of its factory's** dependencies —
  `_create_component` injects the component from the *factory's* dependency
  lookup (`self.dep`), so requesting something the factory didn't declare raises
  `MissingDependenciesError`.
- Implement `_setup`/`_run` or skip them with `skip_setup` / `skip_run`.

All three ultimately derive from `AbstractNode` (a pydantic `BaseModel` + an
`AbstractDependencyMixin` + `ABC`), which supplies the dependency machinery and
lifecycle described below.

---

## Config schema (dict / JSON)

`Graph.from_config` takes `dict[str, dict[str, Any]]`. Each **top-level key is a
namespace**; each value is a factory spec:

```jsonc
{
  "<namespace>": {
    "class": "importable.dotted.path.To.FactoryClass",  // required; popped and imported
    // ...any remaining keys are validated into the factory as pydantic fields...
  }
}
```

- `"class"` is a dotted import path (`module.Class`) resolved via
  `modulon.utils.import_object`. It is popped from the dict; **everything left is
  passed to `FactoryClass.model_validate(...)`.**
- So the shape of the "rest" depends entirely on the factory's fields. For
  example `modulon.log.LogFactory` has a `config: LoggingConfig` field, so its
  spec looks like `{"class": "modulon.log.LogFactory", "config": {...}}`; there is
  no universal `"config"` key.
- A namespace may be **dotted** (`"event.sender"`) — see *Namespaces & subgraphs*.

### Minimal examples (verified against the tests)

```python
from modulon import Graph

config = {
    "log":  {"class": "modulon.log.LogFactory"},                       # uses its defaults
    "date": {"class": "modulon.date.DateFactory", "date": "2024-01-01"} # `date` is a model field
}

graph = await Graph.from_config(config)   # import, validate, wire, and set up

graph.date()          # -> datetime.date(2024, 1, 1)
logger = graph.log("svc")   # -> logging.Logger
logger.info("hello world!")

await graph.run()     # run every factory's `_run()` concurrently
```

---

## How a graph is materialized (`Graph.from_config`)

`from_config` runs four phases; the first three mirror the node lifecycle states
(`INITIALIZED → DEPENDENCIES_RESOLVED → DEPENDENCIES_INJECTED → SETUP → READY`).

1. **Instantiate factories** — for each `namespace: spec`:
   - The namespace must be a `str` (else `TypeError`).
   - `_initialize_and_set_factory`: pop `"class"`, `import_object` it, verify it
     subclasses `AbstractFactory` (skipped for the `log` namespace, else
     `TypeError`).
   - `create_node_from(cls, spec)` = `cls.model_validate(spec)` **then**
     `__node_resolve_and_set_dependencies__()` — pydantic validates the config
     into a model instance and the node resolves its declared dependencies to a
     `set` of namespace strings.
   - Verify `factory.namespace == namespace` (else `FactoryInvalidNamespaceError`).
   - `set_namespace(namespace, factory)` registers it (dotted names create nested
     `Lookup` subgraphs).

2. **Inject dependencies** — for each factory, `inject_node_with(factory, graph)`
   takes `graph.get_subset(factory.resolved_dependencies)` and stores it as the
   factory's private `.dep` lookup. A missing dependency raises
   `MissingDependenciesError`.

3. **Topological setup** — build a `graphlib.TopologicalSorter` from
   `{namespace: resolved_dependencies}`. Process it level by level; within each
   ready level, every factory's `__node_setup__()` (→ your `_setup`) runs
   concurrently inside an `asyncio.TaskGroup`. Dependencies are therefore fully
   set up before their dependents.

4. **Return** the ready `Graph`. Later, `await graph.run()` launches every
   factory's `__node_run__()` (→ your `_run`) together in one `TaskGroup`.

Errors during phases 1–2 get an `add_note` recording which namespace failed, then
re-raise.

---

## Dependency injection with `@requires`

Dependencies are declared with the `requires` decorator (`modulon.graph.requires`,
aka `modulon.core.dependency.Requires`) and are just **namespace strings** naming
other nodes in the graph:

```python
from modulon.graph import AbstractFactory, requires

@requires("date")                     # in addition to the inherited "log"
class ReportFactory(AbstractFactory, node_namespace="report"):
    async def _setup(self) -> None:
        today = self.dep.date()       # reach a dependency through `.dep`
        self.log.info("today is %s", today)
    async def _run(self) -> None: ...
```

- `@requires(...)` on a class merges into `__class_dependencies__`; on an instance
  into `__instance_dependencies__`. Class deps are **inherited across the MRO**, so
  every `AbstractFactory`/`AbstractComponent` inherits `"log"`, and e.g.
  `AbstractEventArchiver` resolves to `{"event.sender", "log"}`.
- A dependency may also be a **`ResolvableDependency`** — any callable
  `(**kwargs) -> set[str]` — resolved to concrete namespace strings during phase 1.
- `.dep` is a `Lookup` containing only the subset of the graph a node declared;
  accessing an undeclared namespace fails.

---

## Namespaces & subgraphs

Namespaces are validated against `^([a-z_]\.?)+$` (lowercase letters, `_`, and
`.`). A **dotted** namespace nests factories into sub-`Lookup`s ("subgraphs"):

```python
config = {
    "log": {"class": "modulon.log.LogFactory"},
    "event.sender": {"class": "modulon.event.sender.EventSenderFactory"},
}
graph = await Graph.from_config(config)
sender = graph.event.sender(MyEvent)   # graph.event is a subgraph Lookup
```

The typed `modulon.graph.Graph` stub advertises the built-in namespaces:
`date: AbstractDateFactory`, `log: AbstractLogFactory`, and the `event:
EventSubGraph` subgraph — so editors autocomplete `graph.date`, `graph.log`,
`graph.event.sender`.

---

## Node lifecycle & class keywords

Every node moves through `NodeState`:
`INITIALIZED → DEPENDENCIES_RESOLVED → DEPENDENCIES_INJECTED → SETUP → READY`.

Two class keywords control the lifecycle hooks (both default `False`):

- `skip_setup=True` — replaces `_setup` with a no-op.
- `skip_run=True` — replaces `_run` with a no-op.

`_setup`/`_run` are `@abstractmethod` on `AbstractNode`, so a concrete factory or
component **must** implement each one *or* skip it via these keywords.

---

## Writing a factory + component (end to end)

```python
from modulon.graph import AbstractFactory, AbstractComponent

class Greeter(AbstractComponent, skip_setup=True, skip_run=True):
    name: str
    prefix: str
    def greet(self) -> str:
        return f"{self.prefix}, {self.name}!"

class GreeterFactory(AbstractFactory, node_namespace="greeter", skip_run=True):
    prefix: str = "Hello"                     # a config field
    async def _setup(self) -> None:
        self.log.info("greeter ready")
    async def __call__(self, name: str) -> Greeter:
        return await self._create_component(Greeter, name=name, prefix=self.prefix)
```

```python
config = {
    "log":     {"class": "modulon.log.LogFactory"},
    "greeter": {"class": "yourpkg.GreeterFactory", "prefix": "Hi"},
}
graph = await Graph.from_config(config)
graph.greeter("world").greet()            # -> "Hi, world!"
```

---

## Source map

| Concern | Location |
| --- | --- |
| Public `Graph`, materialization (`from_config`, topological setup, `run`) | `src/modulon/core/graph.py` |
| `AbstractFactory`, `AbstractNoLogFactory`, `NamespaceMixin`, `_create_component` | `src/modulon/core/factory.py` |
| `AbstractComponent` | `src/modulon/core/component.py` |
| `AbstractNode`, `NodeState`, `LogMixin`, `create_node_from`, `inject_node_with` | `src/modulon/core/node.py` |
| `requires`/`Requires`, dependency resolution | `src/modulon/core/dependency.py` |
| `Lookup` (namespace dict, subgraphs, `get_subset`) | `src/modulon/core/lookup.py` |
| Error types (`FactoryInvalidNamespaceError`, `MissingDependenciesError`, …) | `src/modulon/core/error.py` |
| Public re-exports + typed `Graph` stub | `src/modulon/graph.py`, `src/modulon/__init__.py` |
| Built-in factories (`log`, `date`, `event.*`) | `src/modulon/log.py`, `src/modulon/date.py`, `src/modulon/event/` |
| Tests (usage examples) | `tests/modulon/` |

When answering a modulon question, prefer a short worked config + call example
like those above, and cite the relevant file from this table.
