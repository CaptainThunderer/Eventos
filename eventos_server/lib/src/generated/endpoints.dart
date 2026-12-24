/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart'
    as _iacs;
import 'package:serverpod_auth_idp_server/serverpod_auth_idp_server.dart'
    as _iais;
import '../auth/email_idp_endpoint.dart' as _iuc1hd5t;
import '../auth/jwt_refresh_endpoint.dart' as _inwq3ztq;
import '../greetings/greeting_endpoint.dart' as _il624ik7;
import '../recovery_endpoint.dart' as _i6i0fc1w;

class Endpoints extends _is.EndpointDispatch {
  @override
  void initializeEndpoints(_is.Server server) {
    initializeOwnEndpoints(server);
    modules['serverpod_auth_idp'] = _iais.Endpoints()
      ..initializeOwnEndpoints(server);
    modules['serverpod_auth_core'] = _iacs.Endpoints()
      ..initializeOwnEndpoints(server);
  }

  @override
  void initializeOwnEndpoints(_is.Server server) {
    var endpoints = <String, _is.Endpoint>{
      'account': _iuc1hd5t.AccountEndpoint()
        ..initialize(
          server,
          'account',
          null,
        ),
      'jwtRefresh': _inwq3ztq.JwtRefreshEndpoint()
        ..initialize(
          server,
          'jwtRefresh',
          null,
        ),
      'greeting': _il624ik7.GreetingEndpoint()
        ..initialize(
          server,
          'greeting',
          null,
        ),
      'recovery': _i6i0fc1w.RecoveryEndpoint()
        ..initialize(
          server,
          'recovery',
          null,
        ),
      'acknowledgment': _i6i0fc1w.AcknowledgmentEndpoint()
        ..initialize(
          server,
          'acknowledgment',
          null,
        ),
    };
    connectors['account'] = _is.EndpointConnector(
      name: 'account',
      endpoint: endpoints['account']!,
      methodConnectors: {
        'login': _is.MethodConnector(
          name: 'login',
          params: {
            'username': _is.ParameterDescription(
              name: 'username',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'password': _is.ParameterDescription(
              name: 'password',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['account'] as _iuc1hd5t.AccountEndpoint).login(
                    session,
                    params['username'],
                    params['password'],
                  ),
        ),
        'startLink': _is.MethodConnector(
          name: 'startLink',
          params: {
            'email': _is.ParameterDescription(
              name: 'email',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['account'] as _iuc1hd5t.AccountEndpoint).startLink(
                    session,
                    params['email'],
                  ),
        ),
        'register': _is.MethodConnector(
          name: 'register',
          params: {
            'fullName': _is.ParameterDescription(
              name: 'fullName',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'username': _is.ParameterDescription(
              name: 'username',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'email': _is.ParameterDescription(
              name: 'email',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'password': _is.ParameterDescription(
              name: 'password',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'confirmation': _is.ParameterDescription(
              name: 'confirmation',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'linkRequest': _is.ParameterDescription(
              name: 'linkRequest',
              type: _is.getType<_is.UuidValue?>(),
              nullable: true,
            ),
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['account'] as _iuc1hd5t.AccountEndpoint).register(
                    session,
                    params['fullName'],
                    params['username'],
                    params['email'],
                    params['password'],
                    params['confirmation'],
                    params['linkRequest'],
                    params['code'],
                  ),
        ),
        'requestReset': _is.MethodConnector(
          name: 'requestReset',
          params: {
            'identifier': _is.ParameterDescription(
              name: 'identifier',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['account'] as _iuc1hd5t.AccountEndpoint)
                  .requestReset(
                    session,
                    params['identifier'],
                  ),
        ),
      },
    );
    connectors['jwtRefresh'] = _is.EndpointConnector(
      name: 'jwtRefresh',
      endpoint: endpoints['jwtRefresh']!,
      methodConnectors: {
        'refreshAccessToken': _is.MethodConnector(
          name: 'refreshAccessToken',
          params: {
            'refreshToken': _is.ParameterDescription(
              name: 'refreshToken',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['jwtRefresh'] as _inwq3ztq.JwtRefreshEndpoint)
                      .refreshAccessToken(
                        session,
                        refreshToken: params['refreshToken'],
                      ),
        ),
      },
    );
    connectors['greeting'] = _is.EndpointConnector(
      name: 'greeting',
      endpoint: endpoints['greeting']!,
      methodConnectors: {
        'hello': _is.MethodConnector(
          name: 'hello',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['greeting'] as _il624ik7.GreetingEndpoint).hello(
                    session,
                    params['name'],
                  ),
        ),
      },
    );
    connectors['recovery'] = _is.EndpointConnector(
      name: 'recovery',
      endpoint: endpoints['recovery']!,
      methodConnectors: {
        'organizations': _is.MethodConnector(
          name: 'organizations',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['recovery'] as _i6i0fc1w.RecoveryEndpoint)
                  .organizations(session),
        ),
        'createOrganization': _is.MethodConnector(
          name: 'createOrganization',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['recovery'] as _i6i0fc1w.RecoveryEndpoint)
                  .createOrganization(
                    session,
                    params['name'],
                  ),
        ),
        'overview': _is.MethodConnector(
          name: 'overview',
          params: {},
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['recovery'] as _i6i0fc1w.RecoveryEndpoint)
                  .overview(session),
        ),
        'create': _is.MethodConnector(
          name: 'create',
          params: {
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'names': _is.ParameterDescription(
              name: 'names',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['recovery'] as _i6i0fc1w.RecoveryEndpoint).create(
                    session,
                    params['name'],
                    params['names'],
                    params['start'],
                  ),
        ),
        'host': _is.MethodConnector(
          name: 'host',
          params: {
            'organization': _is.ParameterDescription(
              name: 'organization',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'name': _is.ParameterDescription(
              name: 'name',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'names': _is.ParameterDescription(
              name: 'names',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'assignments': _is.ParameterDescription(
              name: 'assignments',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
            'start': _is.ParameterDescription(
              name: 'start',
              type: _is.getType<DateTime>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['recovery'] as _i6i0fc1w.RecoveryEndpoint).host(
                    session,
                    params['organization'],
                    params['name'],
                    params['names'],
                    params['assignments'],
                    params['start'],
                  ),
        ),
        'requestSeat': _is.MethodConnector(
          name: 'requestSeat',
          params: {
            'code': _is.ParameterDescription(
              name: 'code',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['recovery'] as _i6i0fc1w.RecoveryEndpoint)
                  .requestSeat(
                    session,
                    params['code'],
                  ),
        ),
        'update': _is.MethodConnector(
          name: 'update',
          params: {
            'eventId': _is.ParameterDescription(
              name: 'eventId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'action': _is.ParameterDescription(
              name: 'action',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'value': _is.ParameterDescription(
              name: 'value',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'detail': _is.ParameterDescription(
              name: 'detail',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['recovery'] as _i6i0fc1w.RecoveryEndpoint).update(
                    session,
                    params['eventId'],
                    params['action'],
                    params['version'],
                    params['value'],
                    params['detail'],
                  ),
        ),
      },
    );
    connectors['acknowledgment'] = _is.EndpointConnector(
      name: 'acknowledgment',
      endpoint: endpoints['acknowledgment']!,
      methodConnectors: {
        'respond': _is.MethodConnector(
          name: 'respond',
          params: {
            'eventId': _is.ParameterDescription(
              name: 'eventId',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'version': _is.ParameterDescription(
              name: 'version',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'index': _is.ParameterDescription(
              name: 'index',
              type: _is.getType<int>(),
              nullable: false,
            ),
            'token': _is.ParameterDescription(
              name: 'token',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'action': _is.ParameterDescription(
              name: 'action',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async =>
                  (endpoints['acknowledgment']
                          as _i6i0fc1w.AcknowledgmentEndpoint)
                      .respond(
                        session,
                        params['eventId'],
                        params['version'],
                        params['index'],
                        params['token'],
                        params['action'],
                      ),
        ),
      },
    );
  }
}
