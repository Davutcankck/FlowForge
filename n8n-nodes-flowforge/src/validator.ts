export type ValidationSeverity = 'error' | 'warning' | 'info';

export interface ValidationIssue {
  code: 'V-01' | 'V-02' | 'V-03' | 'V-04' | 'V-05' | 'V-06' | 'V-07';
  severity: ValidationSeverity;
  message: string;
  nodeId?: string;
}

export interface N8nWorkflowNode {
  id?: string;
  name: string;
  type: string;
  parameters?: Record<string, unknown>;
}

export interface N8nConnectionTarget {
  node: string;
  type?: string;
  index?: number;
}

export interface N8nWorkflowJson {
  name?: string;
  nodes: N8nWorkflowNode[];
  connections?: Record<string, { main?: N8nConnectionTarget[][] }>;
}

export interface ValidationReport {
  issues: ValidationIssue[];
  hasErrors: boolean;
  hasWarnings: boolean;
  canExport: boolean;
  requiresConfirmation: boolean;
}

const TRIGGER_TYPES = new Set<string>([
  'n8n-nodes-base.webhook',
  'n8n-nodes-base.scheduleTrigger',
  'n8n-nodes-base.telegramTrigger',
]);

const REQUIRED_PARAMS_BY_TYPE: Record<string, string[]> = {
  'n8n-nodes-base.httpRequest': ['url'],
  'n8n-nodes-base.webhook': ['path'],
};

function expectedOutputsForType(type: string): number {
  return type === 'n8n-nodes-base.if' ? 2 : 1;
}

/**
 * Dart `Validator` (SDD 5.5) kurallarının (V-01..V-07) birebir TypeScript karşılığı.
 */
export function validateWorkflow(workflow: N8nWorkflowJson): ValidationReport {
  const issues: ValidationIssue[] = [];
  const nodes = Array.isArray(workflow.nodes) ? workflow.nodes : [];
  const connections = workflow.connections ?? {};

  const nodesByName = new Map<string, N8nWorkflowNode>();
  const nameCounts = new Map<string, number>();

  for (const node of nodes) {
    nameCounts.set(node.name, (nameCounts.get(node.name) ?? 0) + 1);
    if (!nodesByName.has(node.name)) {
      nodesByName.set(node.name, node);
    }
  }

  // V-01: En az bir trigger olmalı (error)
  const hasTrigger = nodes.some((n) => TRIGGER_TYPES.has(n.type));
  if (!hasTrigger) {
    issues.push({
      code: 'V-01',
      severity: 'error',
      message: 'Workflow must contain at least one trigger node.',
    });
  }

  // Kenarları çıkar & V-06 kontrolü
  const outgoing = new Map<string, string[]>();
  const incomingCount = new Map<string, number>();
  const connectedNames = new Set<string>();

  for (const [sourceName, connObj] of Object.entries(connections)) {
    const mainSlots = connObj?.main ?? [];
    const sourceNode = nodesByName.get(sourceName);
    const maxSlots = sourceNode ? expectedOutputsForType(sourceNode.type) : 1;

    if (sourceNode && mainSlots.length > maxSlots) {
      issues.push({
        code: 'V-06',
        severity: 'error',
        nodeId: sourceNode.id ?? sourceNode.name,
        message: `Node "${sourceName}" has ${mainSlots.length} main outputs (expected at most ${maxSlots}).`,
      });
    }

    for (let slotIndex = 0; slotIndex < mainSlots.length; slotIndex++) {
      const targets = mainSlots[slotIndex] ?? [];
      if (sourceNode && slotIndex >= maxSlots && targets.length > 0) {
        issues.push({
          code: 'V-06',
          severity: 'error',
          nodeId: sourceNode.id ?? sourceNode.name,
          message: `Output index ${slotIndex} out of range for "${sourceName}".`,
        });
      }

      for (const target of targets) {
        if (!nodesByName.has(sourceName) || !nodesByName.has(target.node)) {
          continue;
        }
        connectedNames.add(sourceName);
        connectedNames.add(target.node);
        const list = outgoing.get(sourceName) ?? [];
        list.push(target.node);
        outgoing.set(sourceName, list);
        incomingCount.set(target.node, (incomingCount.get(target.node) ?? 0) + 1);
      }
    }
  }

  // V-02: Başka düğüm varken hiçbir kenarı olmayan trigger (warning)
  if (nodes.length > 1) {
    for (const node of nodes) {
      if (TRIGGER_TYPES.has(node.type) && !connectedNames.has(node.name)) {
        issues.push({
          code: 'V-02',
          severity: 'warning',
          nodeId: node.id ?? node.name,
          message: `Trigger "${node.name}" has no connections.`,
        });
      }
    }
  }

  // V-03: Döngü olmamalı (3-renkli DFS — error)
  const color = new Map<string, 0 | 1 | 2>();
  let cycleNode: string | undefined;

  const dfs = (name: string): void => {
    if (cycleNode !== undefined) return;
    color.set(name, 1);
    for (const next of outgoing.get(name) ?? []) {
      const state = color.get(next) ?? 0;
      if (state === 1) {
        cycleNode = next;
        return;
      }
      if (state === 0) {
        dfs(next);
        if (cycleNode !== undefined) return;
      }
    }
    color.set(name, 2);
  };

  for (const node of nodes) {
    if ((color.get(node.name) ?? 0) === 0) {
      dfs(node.name);
      if (cycleNode !== undefined) break;
    }
  }

  if (cycleNode !== undefined) {
    const found = nodesByName.get(cycleNode);
    issues.push({
      code: 'V-03',
      severity: 'error',
      nodeId: found?.id ?? cycleNode,
      message: 'Cycle detected in workflow.',
    });
  }

  // V-04: Zorunlu parametreler dolu olmalı (warning)
  for (const node of nodes) {
    const required = REQUIRED_PARAMS_BY_TYPE[node.type] ?? [];
    const params = node.parameters ?? {};
    for (const key of required) {
      const value = params[key];
      if (value === undefined || value === null || String(value).trim() === '') {
        issues.push({
          code: 'V-04',
          severity: 'warning',
          nodeId: node.id ?? node.name,
          message: `Node "${node.name}" is missing required parameter "${key}".`,
        });
      }
    }
  }

  // V-05: Node adları benzersiz olmalı (info)
  for (const [name, count] of nameCounts.entries()) {
    if (count > 1) {
      issues.push({
        code: 'V-05',
        severity: 'info',
        message: `Duplicate node name "${name}" appears ${count} times.`,
      });
    }
  }

  // V-07: Trigger dışındaki her düğümün tam 1 gelen kenarı olmalı (error)
  for (const node of nodes) {
    if (TRIGGER_TYPES.has(node.type)) continue;
    const count = incomingCount.get(node.name) ?? 0;
    if (count !== 1) {
      issues.push({
        code: 'V-07',
        severity: 'error',
        nodeId: node.id ?? node.name,
        message: `Node "${node.name}" has ${count} incoming connections (expected exactly 1).`,
      });
    }
  }

  const hasErrors = issues.some((i) => i.severity === 'error');
  const hasWarnings = issues.some((i) => i.severity === 'warning');
  return {
    issues,
    hasErrors,
    hasWarnings,
    canExport: !hasErrors,
    requiresConfirmation: !hasErrors && hasWarnings,
  };
}
