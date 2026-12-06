# Employee login: matricule temporaire and first-login password change

## Login convention

- Employee username is the existing `effectif.username` value, audited as `Nom Prénom` for all 106 active employees.
- The initial credential presented by the employee is their four-digit matricule.
- The four-digit matricule is not stored as an Auth password. The employee-login Edge Function derives a long one-time bootstrap password with HMAC using the server-only Supabase service-role key, then signs in through Supabase Auth.
- The employee must set a personal password of at least 8 characters at first login. The server-side password-change function updates the Auth password and clears `app_metadata.must_change_password` in the same privileged operation.
- The employee-login function continues to apply the existing IP/account rate limits.

## Provisioning

An active company owner/admin can use the Effectifs panel in User Management to preview and provision active employee records in batches of 20. Provisioning is idempotent and does not send email:
- creates a confirmed Supabase Auth account using the employee email;
- sets server-controlled `app_metadata.employee_id` and `must_change_password=true`;
- creates a `company_members` row with the least-privilege `technician` role and `is_active=false`;
- does not map HR labels such as admin/superviseur to application administrator privileges;
- reports invalid records and conflicts without returning matricules or passwords.

The service-role key is used only inside Edge Functions and never exposed to the browser. Do not rotate it while any employee account is still waiting to complete its first login; if key rotation is required, re-provision the pending bootstrap credentials before employees use them.

## Approval and access

The employee first changes the temporary matricule to a personal password. An owner/admin then configures and saves at least one module View permission and approves the account. The approval function verifies:
- caller is an active owner/admin of the company;
- target is a provisioned employee whose Effectif record is still active in that company;
- target has completed the mandatory password change;
- target remains at the initial `technician` role;
- at least one View permission exists.

Only then is the company membership activated. No invitation email or temporary password is sent or displayed by the application.

## Deployment order

Deploy the three new functions and the updated `employee-login` function before deploying the frontend. Keep `employee-login` with `verify_jwt=false` because it is the unauthenticated sign-in endpoint; all provisioning, password-change, and approval functions require JWT verification. Test with one controlled employee account before processing the remaining active employees.
