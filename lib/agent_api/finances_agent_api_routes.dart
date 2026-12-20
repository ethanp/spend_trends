import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shelf_router/shelf_router.dart';

import 'package:finances/agent_api/agent_api_audit_routes.dart';
import 'package:finances/agent_api/agent_api_empower_routes.dart';
import 'package:finances/agent_api/agent_api_empower_tax_basis_routes.dart';
import 'package:finances/agent_api/agent_api_life_plan_routes.dart';
import 'package:finances/agent_api/agent_api_bank_routes.dart';
import 'package:finances/agent_api/agent_api_import_routes.dart';
import 'package:finances/agent_api/agent_api_retirement_routes.dart';
import 'package:finances/agent_api/agent_api_read_routes.dart';
import 'package:finances/agent_api/agent_api_write_routes.dart';

/// Every Finances agent API route, mounted on the shared `AgentApiServer`.
class FinancesAgentApiRoutes({required final ProviderContainer container}) {
  static const defaultPort = 8791;

  void mount(Router router) {
    AgentApiAuditRoutes(container: container).mount(router);
    AgentApiEmpowerRoutes(container: container).mount(router);
    AgentApiEmpowerTaxBasisRoutes(container: container).mount(router);
    AgentApiLifePlanRoutes(container: container).mount(router);
    AgentApiReadRoutes(container: container).mount(router);
    AgentApiWriteRoutes(container: container).mount(router);
    AgentApiImportRoutes(container: container).mount(router);
    AgentApiRetirementRoutes(container: container).mount(router);
    AgentApiBankRoutes(container: container).mount(router);
  }
}
