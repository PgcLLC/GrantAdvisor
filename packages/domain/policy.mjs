export const ROLES = Object.freeze({
  owner: new Set(['workspace.read','organization.write','grants.write','services.share','membership.read','evidence.read','evidence.write','evidence.review','proposal.read','proposal.write','proposal.authorize','award.read','award.write','award.authorize','consulting.authorize']),
  manager: new Set(['workspace.read','grants.write','services.share','evidence.read','evidence.write','proposal.read','proposal.write','award.read','award.write']),
  reviewer: new Set(['workspace.read','evidence.read','evidence.review','proposal.read','proposal.review','award.read','award.review']),
  viewer: new Set(['workspace.read']),
  consultant: new Set(['consulting.read','consulting.write']),
  operator: new Set(['operations.read'])
});
export class HttpError extends Error {
  constructor(status, code, message){super(message);this.status=status;this.code=code;}
}
export function requirePermission(role, permission){
  if(!ROLES[role]?.has(permission)) throw new HttpError(403,'FORBIDDEN','You do not have permission to perform this action.');
}
export function requiredString(value, name, max=300){
  if(typeof value !== 'string' || !value.trim() || value.trim().length > max) throw new HttpError(422,'INVALID_INPUT',`${name} is required and must be at most ${max} characters.`);
  return value.trim();
}
export const GRANT_STAGES = ['Saved','Evaluating','Pursuing','Drafting','In review','Approved for submission','Submitted','Decision pending','Awarded','Declined','Withdrawn','Award setup','Active','Reporting/Closeout','Closed'];
// Phase 0 allows only discovery decisions; review/award transitions will require the PRD gates.
export const FOUNDATION_TRANSITIONS = Object.freeze({Saved:['Evaluating','Withdrawn'],Evaluating:['Pursuing','Withdrawn'],Pursuing:['Drafting','Withdrawn'],Drafting:[], 'In review':[]});
export function validateTransition(from,to){
  if(!FOUNDATION_TRANSITIONS[from]?.includes(to)) throw new HttpError(409,'INVALID_TRANSITION','This transition requires a later workflow or an appropriate approval.');
}
export function isGrantScopeActive(grant, now = new Date()){
  return !!grant && !grant.revoked_at && (!grant.expires_at || Date.parse(grant.expires_at) > now.getTime());
}
