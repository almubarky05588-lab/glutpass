import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { SB_URL, SB_KEY } from './config.js';
export const sb = createClient(SB_URL, SB_KEY);
