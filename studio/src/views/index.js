// View registry and dispatch.

import {
  renderControl,
  renderCost,
  renderInstructions,
  renderMetering,
  renderModule,
  renderOverview,
} from "./main.js";
import { renderBound, renderCompare, renderData, renderVerify } from "./reports.js";
import { renderPolicy } from "./policy.js";
import { renderOptWaterfall } from "./opt_waterfall.js";
import { renderCfgHeatmap } from "./cfg_heatmap.js";
import { renderLiveVerifier } from "./live_verifier.js";
import { setLang } from "../i18n.js";

export const ROUTES = [
  { key: "overview", labelKey: "route.overview", groupKey: null, render: renderOverview, count: (s) => s.artifacts.length },
  {
    key: "module",
    labelKey: "route.module",
    groupKey: "nav.group.structure",
    render: renderModule,
    count: (s) => (s.artifacts.some((a) => a.type === "wasm") ? 1 : 0),
  },
  {
    key: "instructions",
    labelKey: "route.instructions",
    groupKey: "nav.group.structure",
    render: renderInstructions,
    count: (s) => primaryModule(s)?.module.stats.instructions ?? 0,
  },
  {
    key: "control",
    labelKey: "route.control",
    groupKey: "nav.group.structure",
    render: renderControl,
    count: (s) => primaryModule(s)?.module.definedFunctions.length ?? 0,
  },
  {
    key: "metering",
    labelKey: "route.metering",
    groupKey: "nav.group.cost",
    render: renderMetering,
    count: (s) => {
      const a = s.artifacts.find((x) => x.report?.kind === "instrument" && !x.report.fatal);
      return a ? Number(a.report.json.plan.charge_points) : 0;
    },
  },
  {
    key: "cost",
    labelKey: "route.cost",
    groupKey: "nav.group.cost",
    render: renderCost,
    count: (s) => {
      const a = s.artifacts.find((x) => x.report?.kind === "costTable" && !x.report.fatal);
      return a ? a.report.json.entries.length : 0;
    },
  },
  {
    key: "bound",
    labelKey: "route.bound",
    groupKey: "nav.group.evidence",
    render: renderBound,
    count: (s) => s.artifacts.filter((a) => a.report?.kind === "bound" && !a.report.fatal).length,
  },
  {
    key: "verify",
    labelKey: "route.verify",
    groupKey: "nav.group.evidence",
    render: renderVerify,
    count: (s) => s.artifacts.filter((a) => a.report?.kind === "verify" && !a.report.fatal).length,
  },
  {
    key: "compare",
    labelKey: "route.compare",
    groupKey: "nav.group.evidence",
    render: renderCompare,
    count: () => 0,
  },
  {
    key: "data",
    labelKey: "route.data",
    groupKey: "nav.group.workbench",
    render: renderData,
    count: (s) => s.artifacts.length,
  },
  {
    key: "policy",
    labelKey: "route.policy",
    groupKey: "nav.group.live",
    render: renderPolicy,
    count: (s) => (s.live?.status === "ready" ? 6 : 0),
  },
  {
    key: "opt",
    labelKey: "route.opt",
    groupKey: "nav.group.live",
    render: renderOptWaterfall,
    count: (s) => (s.live?.status === "ready" ? 1 : 0),
  },
  {
    key: "cfg",
    labelKey: "route.cfg",
    groupKey: "nav.group.live",
    render: renderCfgHeatmap,
    count: (s) => s.live?.module?.definedFunctions.length ?? primaryModule(s)?.module.definedFunctions.length ?? 0,
  },
  {
    key: "live",
    labelKey: "route.live",
    groupKey: "nav.group.live",
    render: renderLiveVerifier,
    count: (s) => (s.live?.status === "ready" ? 1 : 0),
  },
];

function primaryModule(state) {
  return (
    state.artifacts.find((a) => a.type === "wasm" && a.id === state.activeId && a.module) ??
    state.artifacts.find((a) => a.type === "wasm" && a.role === "original" && a.module) ??
    state.artifacts.find((a) => a.type === "wasm" && a.module) ??
    null
  );
}

export const ROUTE_KEYS = new Set(ROUTES.map((r) => r.key));

export function routeFor(key) {
  return ROUTES.find((r) => r.key === key) ?? ROUTES[0];
}

export function renderView(state) {
  setLang(state.lang ?? "zh");
  return routeFor(state.view).render(state);
}
