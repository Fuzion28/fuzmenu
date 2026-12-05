// FuzMenu extension: Phantom-style extras. Points & scrap (free purchases) and the zombie you aim at (freeze, kill, delete), plus Delete spawned AI.
// State on level / entity fields: Kronos GSC loses locals after calls and waits.
#using scripts\common\utility;
// points (namespace_c40c7bec6c50de09): get / set, public game script (same as zm_mod_menu)
#using script_2301d27669c5a079;

#namespace zm_mod_menu_extra;

autoexec ex_init()
{
    if ( !utility::iszm() )
    {
        return;
    }
    level thread ex_wait_menu();
}

function ex_wait_menu()
{
    while ( !isdefined( level.zmm_add_page ) || !isdefined( level.zmm_insert_fn ) )
    {
        wait 0.05;
    }
    if ( !isdefined( level.zmm_ext ) )
    {
        level.zmm_ext = [];
    }
    if ( !isdefined( level.zmm_ext_on ) )
    {
        level.zmm_ext_on = [];
    }
    level.zmm_ext[ "ex_money" ] = &ex_money;
    level.zmm_ext_on[ "ex_money" ] = &ex_money_on;
    level.zmm_ext[ "ex_target" ] = &ex_target;

    [[ level.zmm_insert_fn ]]( "Money", [
        [ "Free purchases", 11, "ex_money", "freebuy" ] ] );
    [[ level.zmm_insert_fn ]]( "Zombies", [
        [ "Target (zombie you aim at)", 2, "ExTarget" ] ] );
    [[ level.zmm_add_page ]]( "ExTarget", "TARGET", [
        [ "Freeze / unfreeze target", 10, "ex_target", "freeze" ],
        [ "Kill target", 10, "ex_target", "kill" ],
        [ "Delete target", 10, "ex_target", "delete" ],
        [ "Delete spawned AI", 10, "ex_target", "clear" ],
        [ "Back", 1, "" ] ] );
}

// ---------------------------------------------------------------- points & scrap

function ex_money_on( what )
{
    return istrue( self.ex_freebuy );
}

function ex_money( what )
{
    self.ex_freebuy = !istrue( self.ex_freebuy );
    if ( self.ex_freebuy )
    {
        self thread ex_free_buy_loop();
    }
    self [[ level.zmm_notify_fn ]]( "Free purchases", 1 );
}

// any points spent are given straight back (as Phantom)
function ex_free_buy_loop()
{
    self endon( "disconnect" );
    self notify( "ex_free_buy" );
    self endon( "ex_free_buy" );
    self.ex_last_pts = self points::function_8f0a9502ff7321a();
    while ( istrue( self.ex_freebuy ) )
    {
        self.ex_cur_pts = self points::function_8f0a9502ff7321a();
        if ( isdefined( self.ex_last_pts ) && isdefined( self.ex_cur_pts ) && self.ex_cur_pts < self.ex_last_pts )
        {
            self points::function_40dc4b206b63ac2e( self.ex_last_pts );
        }
        else
        {
            self.ex_last_pts = self.ex_cur_pts;
        }
        waitframe();
    }
}

// ---------------------------------------------------------------- target

function ex_ai_list()
{
    level.ex_ais = getaiarray();
    if ( !isdefined( level.ex_ais ) )
    {
        level.ex_ais = [];
    }
    return level.ex_ais;
}

// the AI closest to the crosshair (within ~18 degrees), as Phantom's "AI I look at"
function ex_look_target()
{
    level.ex_eye = self geteye();
    level.ex_fwd = anglestoforward( self getplayerangles() );
    level.ex_best = undefined;
    level.ex_bs = -1;
    level.ex_list = ex_ai_list();
    for ( level.ex_i = 0; level.ex_i < level.ex_list.size; level.ex_i++ )
    {
        level.ex_ai = level.ex_list[ level.ex_i ];
        if ( !isdefined( level.ex_ai ) || !isalive( level.ex_ai ) || ( isdefined( level.ex_ai.team ) && isdefined( self.team ) && level.ex_ai.team == self.team ) )
        {
            continue;
        }
        level.ex_d = ( level.ex_ai.origin + ( 0, 0, 40 ) ) - level.ex_eye;
        level.ex_dd = vectordot( level.ex_d, level.ex_d );
        if ( level.ex_dd < 1 )
        {
            continue;
        }
        level.ex_dot = vectordot( level.ex_d, level.ex_fwd );
        if ( level.ex_dot <= 0 || level.ex_dot * level.ex_dot / level.ex_dd < 0.9 )
        {
            continue;
        }
        level.ex_sc = level.ex_dot * level.ex_dot / level.ex_dd * 100000000 - level.ex_dd * 0.01;
        if ( level.ex_sc > level.ex_bs )
        {
            level.ex_bs = level.ex_sc;
            level.ex_best = level.ex_ai;
        }
    }
    return level.ex_best;
}

function ex_release( ai )
{
    if ( istrue( ai.zmm_frozen ) || isdefined( ai.zmm_anchor ) )
    {
        ai unlink();
        if ( isdefined( ai.zmm_anchor ) )
        {
            ai.zmm_anchor delete();
        }
        ai.zmm_anchor = undefined;
        ai.zmm_frozen = 0;
    }
}

function ex_target( what )
{
    if ( what == "clear" )
    {
        level.ex_n = 0;
        level.ex_list = ex_ai_list();
        for ( level.ex_i = 0; level.ex_i < level.ex_list.size; level.ex_i++ )
        {
            level.ex_ai = level.ex_list[ level.ex_i ];
            if ( isdefined( level.ex_ai ) && istrue( level.ex_ai.zmm_spawned ) )
            {
                ex_release( level.ex_ai );
                level.ex_ai delete();
                level.ex_n++;
            }
        }
        self iprintln( "Deleted " + level.ex_n + " spawned AI" );
        return;
    }
    level.ex_t = self ex_look_target();
    if ( !isdefined( level.ex_t ) )
    {
        self [[ level.zmm_notify_fn ]]( "No target", 0 );
        return;
    }
    if ( what == "freeze" )
    {
        if ( istrue( level.ex_t.zmm_frozen ) )
        {
            ex_release( level.ex_t );
            self [[ level.zmm_notify_fn ]]( "Unfrozen", 1 );
            return;
        }
        // same fields as Freeze zombies, so turning that off lets this one go too
        level.ex_t.zmm_frozen = 1;
        level.ex_t.zmm_anchor = spawn( "script_origin", level.ex_t.origin );
        level.ex_t linkto( level.ex_t.zmm_anchor );
        self [[ level.zmm_notify_fn ]]( "Frozen", 1 );
    }
    else if ( what == "kill" )
    {
        ex_release( level.ex_t );
        level.ex_t.no_powerups = 1;
        level.ex_t kill();
        self [[ level.zmm_notify_fn ]]( "Kill target", 1 );
    }
    else
    {
        ex_release( level.ex_t );
        level.ex_t delete();
        self [[ level.zmm_notify_fn ]]( "Delete target", 1 );
    }
}
