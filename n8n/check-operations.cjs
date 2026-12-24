const assert=require('node:assert/strict');
const vm=require('node:vm');
const {nodes,connections}=require('./eventos-operations.json');
const code=name=>nodes.find(n=>n.name===name).parameters.jsCode;
function execute(name,json,original){
 return vm.runInNewContext('(function(){'+code(name)+'})()',{$input:{first:()=>({json})},$:()=>({first:()=>({json:original})})})[0].json;
}
function route(kind,data={},provider={}){
 const body={eventId:1,version:2,index:null,kind,at:1,operationId:'1-2-'+kind+'-1-null',...data};
 const x=execute('Validate and route',{body});
 const target=connections['Operational path'].main[x.route][0].node;
 return target==='Approved client email'?execute('Check provider receipt',provider,x).action:execute(target,x).action;
}
assert.equal(route('task_completed',{ready:[1],waiting:[]}),'release_ready');
assert.equal(route('task_completed',{ready:[],waiting:[1]}),'wait');
assert.equal(route('task_completed',{ready:[2],waiting:[2]}),'invalid');
assert.equal(route('incident_reported',{impact:[1,99]}),'request_review');
assert.equal(route('incident_reported',{impact:[100]}),'invalid');
assert.equal(route('related_report',{index:0,staff:1,score:75,operationId:'1-2-related_report-1-0'}),'append_evidence');
assert.equal(route('priority_increased',{index:0,staff:1,score:75,operationId:'1-2-priority_increased-1-0'}),'refresh_queue');
assert.equal(route('staff_reassigned',{index:0,staff:1,score:75,operationId:'1-2-staff_reassigned-1-0'}),'notify_assignee');
assert.equal(route('incident_escalated',{index:0,staff:1,score:75,operationId:'1-2-incident_escalated-1-0'}),'alert_organizer');
assert.equal(route('priority_increased',{index:0,score:101,operationId:'1-2-priority_increased-1-0'}),'invalid');
assert.equal(route('proposed',{feasibility:'complete'}),'seek_approval');
assert.equal(route('replanning_infeasible',{feasibility:'partial'}),'review_partial');
assert.equal(route('replanning_infeasible',{feasibility:'infeasible'}),'manual_intervention');
assert.equal(route('committed'),'publish_revision');
for(const unresolved of [0,1])assert.equal(route('report_generated',{metrics:{activities:3,completed:3-unresolved,unresolved,openIssues:0}}),unresolved?'follow_up':'final_review');
const email={approved:true,to:'test@example.invalid',message:'Approved'};
assert.equal(route('email_approved',{...email,approved:false}),'invalid');
assert.equal(route('email_approved',email,{statusCode:200,body:{id:'mock'}}),'provider_accepted');
assert.equal(route('email_approved',email,{statusCode:403}),'permanent_failure');
assert.equal(route('email_approved',email,{statusCode:503}),null);
console.log('Operations branch checks passed (offline, simulated provider).');
module.exports=function operations(body){
 const x=execute('Validate and route',{body});
 const target=connections['Operational path'].main[x.route][0].node;
 if(target==='Approved client email'){
   return execute('Check provider receipt',{statusCode:503},x);
 }
 return execute(target,x);
};
