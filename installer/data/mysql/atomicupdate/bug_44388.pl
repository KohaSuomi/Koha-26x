use Modern::Perl;
use Koha::Installer::Output qw(say_warning say_success say_info);
use URI::Escape             qw( uri_unescape );

return {
    bug_number  => "44388",
    description => "Remove login credentials stored in search_history.query_cgi",
    up          => sub {
        my ($args) = @_;
        my ( $dbh, $out ) = @$args{qw(dbh out)};

        # userid and password were the names of the login form fields before
        # they have been renamed login_userid and login_password (bug 36102)
        my %strip = map { $_ => 1 } qw(
            login_userid login_password login_op koha_login_context
            csrf_token otp_token auth_forwarded_hash ticket logout.x
            userid password
        );

        my $rows = $dbh->selectall_arrayref(
            q{
                SELECT id, query_cgi FROM search_history
                WHERE query_cgi LIKE '%login\_%'
                   OR query_cgi LIKE '%koha\_login\_context%'
                   OR query_cgi LIKE '%csrf\_token%'
                   OR query_cgi LIKE '%otp\_token%'
                   OR query_cgi LIKE '%auth\_forwarded\_hash%'
                   OR query_cgi LIKE '%ticket%'
                   OR query_cgi LIKE '%logout.x%'
                   OR query_cgi LIKE '%userid%'
                   OR query_cgi LIKE '%password%'
            }, { Slice => {} }
        );

        my $sth     = $dbh->prepare(q{UPDATE search_history SET query_cgi = ? WHERE id = ?});
        my $updated = 0;
        for my $row (@$rows) {
            my @params = split /&/, $row->{query_cgi};
            my @kept   = grep {
                my ($name) = split /=/, $_, 2;
                !$strip{ uri_unescape( $name // q{} ) }
            } @params;
            next if @kept == @params;

            $sth->execute( join( '&', @kept ), $row->{id} );
            $updated++;
        }

        if ($updated) {
            say_success( $out, "Removed login credentials from $updated search_history entries" );
        } else {
            say_info( $out, "No search_history entries contained login credentials" );
        }
    },
};
