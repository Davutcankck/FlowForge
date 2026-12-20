import { validateWorkflow, type N8nWorkflowJson } from './validator.js';

interface NodeExecutionItem {
  json: Record<string, unknown>;
}

interface NodeExecutionContext {
  getInputData(): NodeExecutionItem[];
  getNodeParameter(name: string, itemIndex: number): unknown;
}

/**
 * FlowForge Validate — n8n özel node tanımı (SDD 15.3).
 *
 * Gelen workflow JSON nesnesini deterministik olarak V-01..V-07 kurallarıyla
 * denetler ve rapor döndürür (LLM kullanmaz).
 */
export class FlowForgeValidate {
  description = {
    displayName: 'FlowForge Validate',
    name: 'flowForgeValidate',
    group: ['transform'],
    version: 1,
    description: 'Validates an n8n workflow JSON using FlowForge rules (V-01..V-07)',
    defaults: {
      name: 'FlowForge Validate',
    },
    inputs: ['main'],
    outputs: ['main'],
    properties: [
      {
        displayName: 'Workflow JSON',
        name: 'workflowJson',
        type: 'string',
        default: '',
        description: 'Optional raw n8n workflow JSON string (uses incoming item json if empty)',
      },
    ],
  };

  async execute(this: NodeExecutionContext): Promise<NodeExecutionItem[][]> {
    const items = this.getInputData();
    const results: NodeExecutionItem[] = [];

    for (let i = 0; i < items.length; i++) {
      const rawParam = this.getNodeParameter('workflowJson', i);
      const workflow: N8nWorkflowJson =
        typeof rawParam === 'string' && rawParam.trim().length > 0
          ? (JSON.parse(rawParam) as N8nWorkflowJson)
          : (items[i].json as unknown as N8nWorkflowJson);

      const report = validateWorkflow(workflow);
      results.push({
        json: {
          ...report,
          workflowName: workflow.name ?? '',
        },
      });
    }

    return [results];
  }
}
