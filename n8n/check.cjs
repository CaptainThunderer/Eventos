// Offline contract harness for the expressions in our exported workflow.
// Does not require or start an n8n installation.
const assert = require('node:assert/strict');
const http = require('node:http');
const vm = require('node:vm');
const {spawn} = require('node:child_process');
const workflow = require('./eventos-recovery.json');
const node = name => workflow.nodes.find(n => n.name === name);
function decide(body) {
  const expression = node('Recovery decision').parameters.output.slice(3,-2);
  const port = vm.runInNewContext(expression, {$json: {body}});
  const target = workflow.connections['Recovery decision'].main[port][0].node;
  const script = node(target).parameters.jsCode;
  return vm.runInNewContext('(function(){'+script+'})()', {
    $input:{first:()=>({json:{body}})}
  })[0].json;
}
for(const [kind,action] of Object.entries({
  "proposal_accepted": "acknowledge",
  "authorized_constraint": "replan",
  "review_required": "notify_organizer",
  "organizer_approval": "notify_approval",
  "organizer_denial": "retain_schedule",
  "invalid_request": "reject_invalid",
  "unauthorized_stakeholder": "reject_unauthorized",
  "duplicate_conflict": "ignore_duplicate",
  "stale_response": "ignore_stale",
  "replanning_infeasible": "request_intervention",
  "notification_failure": "review_delivery",
  "review_timeout": "escalate_review",
  "workflow_fallback": "local_recovery",
  "maximum_recovery_attempts_reached": "stop",
  "manual_escalation": "alert_organizer",
  "human_intervention_required": "escalate",
  "acknowledgment_timeout": "review_timeout",
  "replanning_required": "track_recovery",
  "notify": "queued",
  "committed": "publish",
  "other": "record"
})) {
  const reply=decide({kind,eventId:8,version:2});
  assert.equal(reply.action,action);
  assert.equal(reply.eventId,8);
  assert.equal(reply.version,2);
}
console.log('All policy workflow outputs passed.');
if(process.argv.includes('--integration')){
 const operations=require('./check-operations.cjs');
 const receipts=new Set();
 const received=new Set();
 const server=http.createServer(async(req,res)=>{
   assert.equal(req.headers['x-eventos-key'],'local-check');
   let raw='';
   for await(const chunk of req)raw+=chunk;
   const body=JSON.parse(raw);
   received.add(body.kind);
   res.setHeader('content-type','application/json');
   if(req.url==='/operations'){
     const reply=operations(body);
     receipts.add(reply.action);
     res.end(JSON.stringify(reply));
     return;
   }
   if(body.kind==='authorized_constraint'&&body.index===2){
     res.writeHead(503);res.end();return;
   }
   res.end(JSON.stringify(decide(body)));
 });
 server.listen(0,'127.0.0.1',()=>{
   const child=spawn(process.platform==='win32'?'cmd.exe':'dart',
     process.platform==='win32'?['/d','/c','dart test test/integration/recovery_test.dart -r expanded']:['test','test/integration/recovery_test.dart','-r','expanded'],
     {cwd:require('node:path').resolve(__dirname,'../eventos_server'),
      stdio:'inherit',env:{...process.env,
       EVENTOS_N8N_URL:'http://127.0.0.1:'+server.address().port,
       EVENTOS_OPERATIONS_URL:'http://127.0.0.1:'+server.address().port+'/operations',
       EVENTOS_N8N_KEY:'local-check'}});
   child.on('exit',code=>{
      server.close();
      assert.equal(code,0);
      for(const action of ['request_review','release_ready','follow_up','manual_intervention','seek_approval','publish_revision']){
        assert.ok(receipts.has(action),action);
      }
      for(const kind of ['review_required','organizer_approval','organizer_denial','authorized_constraint','duplicate_conflict','replanning_infeasible','replanning_required','notify','proposal_accepted','notification_failure','stale_response']){
        assert.ok(received.has(kind),kind);
      }
      console.log('Verified webhook events from the integration tests.');
   });
 });
}
