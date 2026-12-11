update public.iam_roles
set label_fr='Super Administrateur', label_en='Super Admin', label_ar='مدير أعلى'
where role_key='owner' and role_kind='system';

update public.iam_roles
set label_fr='Lecteur', label_en='Viewer', label_ar='قارئ'
where role_key='read_only' and role_kind='system';
