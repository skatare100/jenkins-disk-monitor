pipeline {
    agent { label 'windows' }

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 15, unit: 'MINUTES')
    }

    parameters {
        string(name: 'DISK_WARNING_PERCENT', defaultValue: '15', description: 'Fail when a fixed volume has less than this percentage free.')
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Check disk space') {
            steps {
                powershell '''
                    $threshold = [int]$env:DISK_WARNING_PERCENT
                    if ($threshold -lt 1 -or $threshold -gt 100) {
                        throw "DISK_WARNING_PERCENT must be between 1 and 100."
                    }
                    $reportPath = Join-Path $env:WORKSPACE 'disk_space_report.html'
                    .\check_disk.ps1 -OutputPath $reportPath -WarningThresholdPercent $threshold
                '''
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: 'disk_space_report.html', allowEmptyArchive: true, fingerprint: true
        }
    }
}
