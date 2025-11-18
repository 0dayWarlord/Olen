      *>this copybook provides the public interface for the olen framework
      *>include this in your program to use olen's routing, middleware, and http features
      *
      *>context structure
           COPY "olen-context.cpy".
      *
      *>public api entry points
      *>these are the main procedures developers will call
      *
      *>initialization
      *>perform init-olen
      *>initializes the olen framework (routing table, middleware chain, etc)
      *
      *>route registration
      *>perform olen-register-get using path-string handler-section-name
      *>perform olen-register-post using path-string handler-section-name
      *>perform olen-register-put using path-string handler-section-name
      *>perform olen-register-delete using path-string handler-section-name
      *>perform olen-register-route using method-string path-string handler-section-name
      *
      *>middleware
      *>perform olen-use-middleware using middleware-section-name
      *
      *>plugins
      *>perform olen-register-plugin using plugin-init-section-name
      *
      *>server
      *>perform olen-listen using port-number
      *
      *>context helpers (called from handlers)
      *>perform olen-set-response-status using olen-context status-code
      *>perform olen-set-response-body using olen-context body-string
      *>perform olen-set-response-header using olen-context header-name header-value
      *>perform olen-set-json-response using olen-context json-string
      *>perform olen-get-param using olen-context param-name param-value
      *>perform olen-get-query-param using olen-context param-name param-value
      *
      *>validation
      *>perform olen-validate-int-param using olen-context param-name min-value max-value validation-result
      *>perform olen-validate-required-field using field-value field-name validation-result
      *>perform olen-validate-string-length using field-value min-length max-length validation-result

