import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

import { validateWorkflow, type N8nWorkflowJson } from '../src/validator.ts';

const __dirname = dirname(fileURLToPath(import.meta.url));
const goldensDir = resolve(__dirname, '../../test/goldens');

function loadGolden(fileName: string): N8nWorkflowJson {
  const raw = readFileSync(resolve(goldensDir, fileName), 'utf8');
  return JSON.parse(raw) as N8nWorkflowJson;
}

describe('FlowForge Validate (TS) — Cross-validation with Dart goldens (SDD 15.3)', () => {
  it('Dart golden linear.n8n.json passes with zero errors', () => {
    const wf = loadGolden('linear.n8n.json');
    const report = validateWorkflow(wf);
    assert.equal(report.hasErrors, false);
    assert.equal(report.canExport, true);
  });

  it('Dart golden if_branch.n8n.json passes with zero errors', () => {
    const wf = loadGolden('if_branch.n8n.json');
    const report = validateWorkflow(wf);
    assert.equal(report.hasErrors, false);
    assert.equal(report.canExport, true);
  });

  it('V-01: missing trigger is reported as error', () => {
    const report = validateWorkflow({
      nodes: [{ id: '1', name: 'HTTP', type: 'n8n-nodes-base.httpRequest', parameters: { url: 'https://example.com' } }],
      connections: {},
    });
    assert.equal(report.hasErrors, true);
    assert.ok(report.issues.some((i) => i.code === 'V-01' && i.severity === 'error'));
  });

  it('V-02: disconnected trigger with other nodes is warning', () => {
    const report = validateWorkflow({
      nodes: [
        { id: '1', name: 'Webhook', type: 'n8n-nodes-base.webhook', parameters: { path: 'a' } },
        { id: '2', name: 'Telegram', type: 'n8n-nodes-base.telegram' },
      ],
      connections: {},
    });
    assert.ok(report.issues.some((i) => i.code === 'V-02' && i.severity === 'warning'));
  });

  it('V-03: cycle is reported as error', () => {
    const report = validateWorkflow({
      nodes: [
        { id: '1', name: 'Webhook', type: 'n8n-nodes-base.webhook', parameters: { path: 'a' } },
        { id: '2', name: 'A', type: 'n8n-nodes-base.set' },
        { id: '3', name: 'B', type: 'n8n-nodes-base.set' },
      ],
      connections: {
        Webhook: { main: [[{ node: 'A' }]] },
        A: { main: [[{ node: 'B' }]] },
        B: { main: [[{ node: 'A' }]] },
      },
    });
    assert.equal(report.hasErrors, true);
    assert.ok(report.issues.some((i) => i.code === 'V-03' && i.severity === 'error'));
  });

  it('V-04: missing required httpRequest url or webhook path is warning', () => {
    const report = validateWorkflow({
      nodes: [
        { id: '1', name: 'Webhook', type: 'n8n-nodes-base.webhook', parameters: { path: '' } },
        { id: '2', name: 'HTTP', type: 'n8n-nodes-base.httpRequest', parameters: { url: '' } },
      ],
      connections: {
        Webhook: { main: [[{ node: 'HTTP' }]] },
      },
    });
    assert.equal(report.hasErrors, false);
    assert.equal(report.requiresConfirmation, true);
    assert.equal(report.issues.filter((i) => i.code === 'V-04').length, 2);
  });

  it('V-05: duplicate node names are reported as info', () => {
    const report = validateWorkflow({
      nodes: [
        { id: '1', name: 'Webhook', type: 'n8n-nodes-base.webhook', parameters: { path: 'a' } },
        { id: '2', name: 'Step', type: 'n8n-nodes-base.set' },
        { id: '3', name: 'Step', type: 'n8n-nodes-base.set' },
      ],
      connections: {
        Webhook: { main: [[{ node: 'Step' }]] },
      },
    });
    assert.ok(report.issues.some((i) => i.code === 'V-05' && i.severity === 'info'));
  });

  it('V-06: main output slots exceeding template outputs is error', () => {
    const report = validateWorkflow({
      nodes: [
        { id: '1', name: 'Webhook', type: 'n8n-nodes-base.webhook', parameters: { path: 'a' } },
        { id: '2', name: 'T1', type: 'n8n-nodes-base.telegram' },
        { id: '3', name: 'T2', type: 'n8n-nodes-base.telegram' },
      ],
      connections: {
        Webhook: { main: [[{ node: 'T1' }], [{ node: 'T2' }]] },
      },
    });
    assert.equal(report.hasErrors, true);
    assert.ok(report.issues.some((i) => i.code === 'V-06' && i.severity === 'error'));
  });

  it('V-07: non-trigger node with 0 or 2 incoming edges is error', () => {
    const report = validateWorkflow({
      nodes: [
        { id: '1', name: 'Webhook', type: 'n8n-nodes-base.webhook', parameters: { path: 'a' } },
        { id: '2', name: 'IF', type: 'n8n-nodes-base.if' },
        { id: '3', name: 'MergeTarget', type: 'n8n-nodes-base.telegram' },
        { id: '4', name: 'Orphan', type: 'n8n-nodes-base.gmail' },
      ],
      connections: {
        Webhook: { main: [[{ node: 'IF' }]] },
        IF: { main: [[{ node: 'MergeTarget' }], [{ node: 'MergeTarget' }]] },
      },
    });
    assert.equal(report.hasErrors, true);
    assert.equal(report.issues.filter((i) => i.code === 'V-07').length, 2);
  });
});
